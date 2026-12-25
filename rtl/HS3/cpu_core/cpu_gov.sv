`default_nettype wire

/*
    CPU TIMING TWIN (not silicon)

    The pipeline and the cache of this core get through a program in fewer clocks than the
    SH7709S of a CV1000 board. This module follows the instructions the pipeline has finished
    and works out, clock by clock, how far the real chip would have come. While the pipeline is
    LEAD instructions ahead of that, o_HOLD keeps the next one in ID. Only the pace is changed,
    never what an instruction does.

    What it follows (SH-3 programming manual, "Pipeline Operation"; SH7709S hardware manual,
    sections 5 and 10; the numbers the manuals leave open are fitted to real boards, see CHANGES.md):

    - All five stages move together, one SLOT at a time. A slot takes one clock.
    - Instructions are fetched in pairs, in the IF slot of the one at address 4n or of a branch
      target. A fetch and a data access in one slot take turns: one clock more.
    - The instruction behind a load that needs the loaded value: one clock more. Not on top of
      the clock above.
    - A store writes the cache in the slot after its MA. That slot is a clock longer if it has a
      fetch or a data access of its own.
    - A taken BT/BF leaves two empty slots, a taken delayed branch one. The pair behind the
      branch may still be fetched there, for nothing.
    - A miss waits for its own word, which comes first. Everything else goes on beside the rest of
      the line, except for accesses to that very line. The next miss waits for the line, for the
      line that is written back behind it, and for the bus.

    Code that is fetched past the cache (P2) is not paced: the bus sets its speed here as there.
*/

module cpu_gov #(
    parameter [5:0]  LEAD     = 6'd48,  //instructions the pipeline may be ahead (at most 56, see Queue)
    //cache misses, in CPU clocks
    parameter [4:0]  M_REQ    = 5'd5,   //access to bus request
    parameter [4:0]  M_WORD   = 5'd11,  //bus request to the word that was asked for
    parameter [4:0]  M_STORE  = 5'd4,   //bus request until a store lets the CPU go on
    parameter [4:0]  M_LINE   = 5'd17,  //bus request to the whole line
    parameter [6:0]  M_BUS    = 7'd18,  //clocks the bus is taken
    parameter [3:0]  M_NEXT   = 4'd6,   //whole line to the next bus request
    parameter [4:0]  WB_LOAD  = 5'd16,  //a modified line has to leave first: later bus request of a load or fetch
    parameter [4:0]  WB_STORE = 5'd4,   //  and of a store
    parameter [6:0]  WB_BUS   = 7'd16,  //its way to the memory, right behind the new line
    //RAM accesses past the cache
    parameter [4:0]  UW_CPU   = 5'd13,  //write: bus request until the CPU goes on,
    parameter [6:0]  UW_BUS   = 7'd10,  //  clocks the bus is taken
    parameter [4:0]  UR_CPU   = 5'd20,  //read
    parameter [6:0]  UR_BUS   = 7'd20,
    //pipeline
    parameter [3:0]  MUL_L    = 4'd9,   //clocks behind the first MA slot until MACH/MACL can be read, 32x32
    parameter [3:0]  MUL_W    = 4'd1,   //  and 16x16
    parameter        TGT_ODD  = 1'b1,   //the target of a delayed branch at address 4n+2: one clock more
    parameter        BRA_ODD  = 1'b1    //BRA or BRAF at address 4n+2: one clock more
) (
    /* CLOCK AND RESET */
    input   wire            i_RST_n,
    input   wire            i_CLK,
    input   wire            i_CEN,

    /* EXTERNAL BUS */
    input   wire            i_CKIO_RISE,    //a bus cycle starts with this clock
    input   wire            i_BUS_AWAY,     //refresh, DMAC or another bus master has the bus

    /* INSTRUCTIONS THAT LEFT MA (flops of the pipeline) */
    input   wire            i_VLD,
    input   wire    [15:0]  i_INST,
    input   wire            i_ODD,          //PC[1]
    input   wire            i_P2,           //fetched past the cache
    input   wire            i_BT_TAKEN,     //a taken BT or BF
    input   wire            i_SLOT_TAKEN,   //the delay slot of a taken branch
    input   wire    [11:0]  i_PC_LINE,      //which cache line it came from (hash)
    input   wire            i_F_MISS,       //it had to come from memory,
    input   wire            i_F_WB,         //  and threw out a modified line
    input   wire            i_D_LOAD,       //data access: load, or anything else that reads
    input   wire            i_D_STORE,
    input   wire            i_D_PAST,       //  past the cache,
    input   wire            i_D_RAM,        //  in the SDRAM area
    input   wire            i_D_MISS,
    input   wire            i_D_WB,
    input   wire    [11:0]  i_D_LINE,       //cache line (hash)
    input   wire    [7:0]   i_D_WAIT,       //clocks it was in MA

    output  logic           o_HOLD
);

(* direct_enable *) wire cen = i_CEN;

///////////////////////////////////////////////////////////
//////  Decode
////

//what an instruction does in its MA slot
typedef enum logic [3:0] {
    K_NONE,
    K_LD, K_LD_M, K_LD_MW,          //load: hit, miss, miss that throws out a modified line
    K_ST, K_ST_M, K_ST_MW,
    K_UW, K_UR,                     //RAM past the cache
    K_WAIT,                         //anything else past the cache takes as long as it took here
    K_MULL, K_MULW, K_MAC           //MAC: moves to or from MACH/MACL
} kind_t;

typedef struct packed {
    kind_t          kind;
    logic           use_ld;         //needs what the instruction before it loads
    logic   [2:0]   x;              //clocks its EX slot takes longer
    logic   [11:0]  d;              //data line, or K_WAIT's clocks
} body_t;

typedef struct packed {
    logic           odd;
    logic           p2;
    logic           bt_taken;
    logic           slot_taken;
    logic           miss;
    logic           wb;
    logic   [11:0]  line;
    body_t          b;
} rec_t;                            //38 bits

wire    [3:0]   op  = i_INST[15:12];
wire    [3:0]   sub = i_INST[3:0];
wire    [3:0]   mid = i_INST[11:8];

//registers it reads (manual, section 8)
wire            rd_n = (op == 4'h0 && (sub == 4'h3 || sub[3:2] == 2'b01 || sub == 4'hF)) ||
                       op == 4'h1 || op == 4'h2 || op == 4'h3 || op == 4'h4 || op == 4'h7;
wire            rd_m = (op == 4'h0 && sub[2]) || op == 4'h1 || op == 4'h2 || op == 4'h3 ||
                       (op == 4'h4 && sub[3:2] == 2'b11) || op == 4'h5 || op == 4'h6 ||
                       (op == 4'h8 && !mid[3] && !mid[1]);
wire            rd_0 = (op == 4'h0 && sub[2] && sub[1:0] != 2'b11) ||
                       (op == 4'h8 && (mid[3:1] == 3'b000 || mid == 4'h8)) ||
                       (op == 4'hC && (mid[3] || (!mid[2] && mid[1:0] != 2'b11)));
//register it loads
wire            ld_0   = op == 4'h8 || op == 4'hC;
wire            sts_mac= op == 4'h0 && sub == 4'hA && i_INST[7:5] == 3'b000;
wire            lds_mac= op == 4'h4 && sub == 4'hA && i_INST[7:5] == 3'b000;
wire            to_gpr = (i_D_LOAD && op != 4'h4 && !(op == 4'hC && mid[3]) && !(op == 4'h0 && sub == 4'h3)) || sts_mac;

wire            mul_l  = (op == 4'h0 && sub[2:0] == 3'h7) || (op == 4'h3 && sub[2:0] == 3'h5);
wire            mul_w  = (op == 4'h2 && sub[3:1] == 3'b111) || (op == 4'h4 && sub == 4'hF);
wire            bra    = op == 4'hA || (op == 4'h0 && i_INST[7:0] == 8'h23);

rec_t           dec;
logic           prev_ld;            //the instruction before loads
logic   [3:0]   prev_dst;
always_comb begin
    dec.odd        = i_ODD;
    dec.p2         = i_P2;
    dec.bt_taken   = i_BT_TAKEN;
    dec.slot_taken = i_SLOT_TAKEN;
    dec.miss       = i_F_MISS;
    dec.wb         = i_F_WB;
    dec.line       = i_PC_LINE;
    dec.b.use_ld   = prev_ld && ((rd_n && mid == prev_dst) || (rd_m && i_INST[7:4] == prev_dst) ||
                                 (rd_0 && prev_dst == 4'd0));
    dec.b.x        = {2'b00, BRA_ODD && bra && i_ODD};
    dec.b.d        = i_D_LINE;
    if(mul_l)                       dec.b.kind = K_MULL;
    else if(mul_w)                  dec.b.kind = K_MULW;
    else if(sts_mac || lds_mac)     dec.b.kind = K_MAC;
    else if(!i_D_LOAD && !i_D_STORE)dec.b.kind = K_NONE;
    else if(i_D_PAST) begin
        dec.b.kind = !i_D_RAM ? K_WAIT : i_D_STORE ? K_UW : K_UR;
        if(!i_D_RAM) dec.b.d = {4'd0, i_D_WAIT};
    end
    else if(i_D_STORE)              dec.b.kind = !i_D_MISS ? K_ST : i_D_WB ? K_ST_MW : K_ST_M;
    else                            dec.b.kind = !i_D_MISS ? K_LD : i_D_WB ? K_LD_MW : K_LD_M;
end

///////////////////////////////////////////////////////////
//////  Queue
////

/*
    64 places. o_HOLD acts in ID, with up to six instructions between there and the queue
    (EX, MA, WB, the write register, and two more that enter before the hold is seen).

    The pipeline needs a good lead. An instruction comes here when it is done, so one that
    missed the cache is heard of only after the pipeline has waited for its line. With the
    lead used up the twin has to wait too, and that time is lost.
*/
rec_t           wr_q;
logic           wr_vld;
logic   [5:0]   wp, rp;
logic   [6:0]   level;
(* ramstyle = "MLAB, no_rw_check" *) logic [$bits(rec_t)-1:0] q_mem [0:63];
rec_t           head;
assign          head     = rec_t'(q_mem[rp]);
wire            head_vld = level != 7'd0;
logic           pop;

always_ff @(posedge i_CLK) if(cen && wr_vld) q_mem[wp] <= wr_q;

always_ff @(posedge i_CLK or negedge i_RST_n) begin
    if(!i_RST_n) begin
        wr_q     <= '0;
        wr_vld   <= 1'b0;
        prev_ld  <= 1'b0;
        prev_dst <= 4'd0;
        wp       <= 6'd0;
        rp       <= 6'd0;
        level    <= 7'd0;
        o_HOLD   <= 1'b0;
    end
    else begin if(cen) begin
        wr_vld <= i_VLD;
        wr_q   <= dec;
        if(i_VLD) begin
            prev_ld  <= to_gpr;
            prev_dst <= ld_0 ? 4'd0 : mid;
        end
        if(wr_vld) wp <= wp + 6'd1;
        if(pop)    rp <= rp + 6'd1;
        level  <= level + {6'd0, wr_vld} - {6'd0, pop};
        o_HOLD <= level >= {1'b0, LEAD};
    end end
end

///////////////////////////////////////////////////////////
//////  Slots
////

//IF: an instruction, or an empty slot that may hold a useless fetch
logic           if_fetch, if_miss, if_wb, if_swap;
logic   [11:0]  if_line;
body_t          if_b, id_b, ex_b, ma_b;     //IF, ID, EX, MA; empty: all 0
logic   [1:0]   gap;                        //empty slots still to come in IF
logic           gap_f0, gap_f1;             //  and which of them fetch (f0: the last one, f1: the one before)
logic           gap_swap;                   //the empty slot passes the delay slot in front of it
logic           tgt;                        //the next instruction is a branch target,
logic           tgt_dly;                    //  of a delayed branch
logic           mul2;                       //the empty slot behind MUL.L is its second MA
logic           if_mul2, id_mul2, ex_mul2;

localparam body_t EMPTY = body_t'('0);
function automatic logic k_cache(input kind_t k);   //uses the cache port in MA
    case(k)
        K_LD, K_LD_M, K_LD_MW, K_ST, K_ST_M, K_ST_MW, K_UW, K_UR, K_WAIT: k_cache = 1'b1;
        default:                                                          k_cache = 1'b0;
    endcase
endfunction
function automatic logic k_store(input kind_t k);   //writes the cache a slot later
    k_store = k == K_ST || k == K_ST_M || k == K_ST_MW;
endfunction
function automatic logic k_mul(input kind_t k);
    k_mul = k == K_MULL || k == K_MULW;
endfunction
function automatic logic k_load(input kind_t k);    //its value is there at the end of MA
    k_load = k == K_LD || k == K_LD_M || k == K_LD_MW || k == K_UR || k == K_WAIT;
endfunction

//the slot under way: what is still to do in it, in this order
logic           s_st;       //the store before it writes the cache
logic           s_data;     //data access, multiply or an idle clock
logic           s_fetch;    //instruction fetch
logic           s_use;      //the instruction in EX waits for the value
logic   [2:0]   s_x;        //longer for other reasons
logic           s_mac;      //MA waits for the multiplier

//the next slot
wire            fe_ok    = gap != 2'd0 || head_vld;
wire            nx_gap   = gap != 2'd0;
wire            nx_fetch = nx_gap ? (gap == 2'd1 ? gap_f0 : gap_f1)
                                  : (!head.p2 && (!head.odd || tgt));
body_t          nx_ex_b;
assign          nx_ex_b  = if_swap ? EMPTY : id_b;
wire            nx_ma_m  = k_cache(ex_b.kind);
wire            nx_ma_mul= k_mul(ex_b.kind);
wire            nx_mac   = ex_b.kind == K_MAC;
wire            nx_data  = nx_ma_m || nx_ma_mul || ex_mul2 || !nx_fetch;     //or nothing at all, which is a clock too
wire            nx_use   = nx_ex_b.use_ld && ((k_load(ex_b.kind) && !nx_fetch) || nx_mac);
wire            nx_st    = k_store(ma_b.kind) && (nx_ma_m || nx_fetch) && !nx_ma_mul && !nx_mac;

logic           data_done, fetch_done, mac_ok1, mac_ok0;
wire            in_st    = s_st;
wire            in_data  = !s_st && s_data;
wire            in_fetch = !s_st && !s_data && s_fetch;
wire            in_use   = !s_st && !s_data && !s_fetch && s_use;
wire            in_x     = !s_st && !s_data && !s_fetch && !s_use && s_x != 3'd0;
wire            use_done = !s_mac || mac_ok0;
wire            slot_end = !in_st &&
                           (in_data  ? data_done  && !s_fetch && !s_use && s_x == 3'd0 :
                            in_fetch ? fetch_done && !s_use && s_x == 3'd0 :
                            in_use   ? use_done   && s_x == 3'd0 : s_x <= 3'd1) &&
                           (!s_mac || s_use || mac_ok1);
wire            adv      = slot_end && fe_ok;
assign          pop      = adv && !nx_gap;

always_ff @(posedge i_CLK or negedge i_RST_n) begin
    if(!i_RST_n) begin
        {if_fetch, if_miss, if_wb, if_swap, if_line} <= '0;
        {if_b, id_b, ex_b, ma_b} <= '0;
        {gap, gap_f0, gap_f1, gap_swap, tgt, tgt_dly} <= '0;
        {mul2, if_mul2, id_mul2, ex_mul2} <= '0;
        {s_st, s_data, s_fetch, s_use, s_x, s_mac} <= '0;
    end
    else begin if(cen) begin
        if(in_st)                    s_st    <= 1'b0;
        if(in_data  && data_done)    s_data  <= 1'b0;
        if(in_fetch && fetch_done)   s_fetch <= 1'b0;
        if(in_use   && use_done)     {s_use, s_mac} <= 2'b00;
        if(in_x)                     s_x     <= s_x - 3'd1;

        if(adv) begin
            s_st    <= nx_st;
            s_data  <= nx_data;
            s_fetch <= nx_fetch;
            s_use   <= nx_use;
            s_x     <= nx_ex_b.x;
            s_mac   <= nx_mac;

            ma_b    <= ex_b;
            ex_b    <= nx_ex_b;
            ex_mul2 <= !if_swap && id_mul2;
            if(!if_swap) begin
                id_b    <= if_b;
                id_mul2 <= if_mul2;
            end

            if_fetch <= nx_fetch;
            if_swap  <= nx_gap && gap_swap;
            if_mul2  <= nx_gap && mul2 && gap == 2'd1;
            if(nx_gap) begin
                if_b     <= EMPTY;
                if_miss  <= 1'b0;
                gap      <= gap - 2'd1;
                gap_swap <= 1'b0;
            end
            else begin
                if_b     <= head.b;
                if(TGT_ODD && tgt_dly && head.odd) if_b.x <= head.b.x + 3'd1;
                if_line  <= head.line;
                if_miss  <= head.miss && nx_fetch;
                if_wb    <= head.wb;
                tgt      <= head.bt_taken || head.slot_taken;
                tgt_dly  <= head.slot_taken;
                mul2     <= head.b.kind == K_MULL;
                gap      <= head.bt_taken ? 2'd2 : {1'b0, head.slot_taken} + {1'b0, head.b.kind == K_MULL};
                gap_swap <= head.slot_taken;
                //the pair behind the branch: fetched in its EX slot, if it is a new one
                gap_f1   <= !head.p2 && head.slot_taken && head.odd && head.b.kind == K_MULL;
                gap_f0   <= !head.p2 && (head.bt_taken ? !head.odd : head.slot_taken && head.odd && head.b.kind != K_MULL);
            end
        end
    end end
end

///////////////////////////////////////////////////////////
//////  Memory
////

logic           asked;          //the access under way has started
logic   [7:0]   cnt;            //its clocks still to go (K_UW, K_UR, K_WAIT)
logic           pend;           //a miss waits for its bus request
logic   [5:0]   pend_cnt;
logic           pend_wb;
logic   [11:0]  pend_line;
logic           fill;           //a line is coming in
logic   [4:0]   fill_t;
logic   [11:0]  fill_line;
logic   [3:0]   next_cnt;       //clocks until the next line may be asked for
logic   [6:0]   bus_cnt;        //clocks the bus is still taken
logic   [3:0]   mac_cnt;
//The access in MA, and the fetch, go to the line in fill_line (compared a clock ahead, with what each side will be then)
logic           d_same, i_same;

wire            bus_ok   = bus_cnt == 7'd0 && !i_BUS_AWAY && i_CKIO_RISE;
wire            go_fill  = pend && pend_cnt == 6'd0 && !fill && next_cnt == 4'd0 && bus_ok;

wire            d_ld_m   = ma_b.kind == K_LD_M || ma_b.kind == K_LD_MW;
wire            d_st_m   = ma_b.kind == K_ST_M || ma_b.kind == K_ST_MW;
wire            d_ram    = ma_b.kind == K_UW   || ma_b.kind == K_UR;
wire            d_wb     = ma_b.kind == K_LD_MW || ma_b.kind == K_ST_MW;
wire            ask_miss = !asked && ((in_data && (d_ld_m || d_st_m)) || (in_fetch && if_miss));
wire            ask_ram  = !asked && in_data && d_ram && !fill && bus_ok;
wire            ask_wait = !asked && in_data && ma_b.kind == K_WAIT;
wire            got_word = asked && !pend && fill && fill_t == M_WORD  - 5'd1;
wire            got_st   = asked && !pend && fill && fill_t == M_STORE - 5'd1;
wire            cnt_end  = asked && cnt == 8'd1;

always_comb begin
    unique case(ma_b.kind)
        K_LD, K_ST:         data_done = !(fill && d_same);
        K_LD_M, K_LD_MW:    data_done = got_word;
        K_ST_M, K_ST_MW:    data_done = got_st;
        K_UW, K_UR:         data_done = cnt_end;
        K_WAIT:             data_done = cnt_end || (!asked && ma_b.d[7:1] == 7'd0);
        K_MULL, K_MULW:     data_done = mac_cnt == 4'd0;
        default:            data_done = 1'b1;       //also the second MA of MUL.L
    endcase
end
assign  fetch_done = if_miss ? got_word : !(fill && i_same);
assign  mac_ok0    = mac_cnt == 4'd0;
assign  mac_ok1    = mac_cnt[3:1] == 3'd0;

always_ff @(posedge i_CLK or negedge i_RST_n) begin
    if(!i_RST_n) begin
        asked <= 1'b0;
        cnt   <= 8'd0;
        {pend, pend_cnt, pend_wb, pend_line} <= '0;
        {fill, fill_t, fill_line, next_cnt} <= '0;
        bus_cnt <= 7'd0;
        mac_cnt <= 4'd0;
        {d_same, i_same} <= '0;
    end
    else begin if(cen) begin
        if((in_data && data_done) || (in_fetch && fetch_done)) asked <= 1'b0;
        else if(ask_miss || ask_ram || ask_wait)               asked <= 1'b1;

        d_same <= adv ? (go_fill ? ex_b.d == pend_line : ex_b.d == fill_line)
                      : (go_fill ? ma_b.d == pend_line : ma_b.d == fill_line);
        i_same <= pop ? (go_fill ? head.line == pend_line : head.line == fill_line)
                      : (go_fill ? if_line == pend_line : if_line == fill_line);

        if(ask_ram)          cnt <= {3'd0, ma_b.kind == K_UW ? UW_CPU : UR_CPU} - 8'd1;
        else if(ask_wait)    cnt <= ma_b.d[7:0] - 8'd1;
        else if(cnt != 8'd0) cnt <= cnt - 8'd1;

        if(ask_miss) begin
            pend      <= 1'b1;
            pend_cnt  <= {1'b0, M_REQ} - 6'd1 + (!(in_data ? d_wb : if_wb) ? 6'd0 :
                                                 (in_data && d_st_m)       ? {1'b0, WB_STORE} : {1'b0, WB_LOAD});
            pend_wb   <= in_data ? d_wb : if_wb;
            pend_line <= in_data ? ma_b.d : if_line;
        end
        else begin
            if(pend_cnt != 6'd0) pend_cnt <= pend_cnt - 6'd1;
            if(go_fill)          pend     <= 1'b0;
        end

        fill_t <= go_fill ? 5'd1 : fill_t + 5'd1;
        if(go_fill) begin
            fill      <= 1'b1;
            fill_line <= pend_line;
        end
        else if(fill && fill_t == M_LINE - 5'd1) begin
            fill     <= 1'b0;
            next_cnt <= M_NEXT;
        end
        if(next_cnt != 4'd0) next_cnt <= next_cnt - 4'd1;

        if(go_fill)          bus_cnt <= M_BUS - 7'd1 + (pend_wb ? WB_BUS : 7'd0);
        else if(ask_ram)     bus_cnt <= (ma_b.kind == K_UW ? UW_BUS : UR_BUS) - 7'd1;
        else if(bus_cnt != 7'd0 && !i_BUS_AWAY) bus_cnt <= bus_cnt - 7'd1;

        if(in_data && data_done && ma_b.kind == K_MULL)      mac_cnt <= MUL_L;
        else if(in_data && data_done && ma_b.kind == K_MULW) mac_cnt <= MUL_W;
        else if(mac_cnt != 4'd0)                             mac_cnt <= mac_cnt - 4'd1;
    end end
end

endmodule
