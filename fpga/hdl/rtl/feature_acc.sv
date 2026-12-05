`timescale 1ns / 1ps
// Window energies and record features.
//  * Two block RAMs: C_M[i] = eM(1)+..+eM(i), C_S[i] = eS(1)+..+eS(i)  (C[0] = 0)
//  * On an event (systole/diastole window [a,b]):
//      mM = (C_M[b] - C_M[a-1]) / (b-a+1),  mS = same for the S band   -> 2 parallel dividers
//  * Systole: nMur check (mM*MURDEN > EdE*MURNUM), EsE/EsS exponential average
//    Diastole: EdE exponential average.   Bit-exact with pcg_chain.m.
module feature_acc
    import pcg_params_pkg::*;
#(
    parameter int ENV_BITS = 20,
    parameter int IDX_W    = 16,
    parameter int CUM_W    = 32,
    parameter int DEPTH    = 16384
)(
    input  logic                clk,
    input  logic                rst,
    input  logic                env_valid,      // eS and eM arrive in the same cycle
    input  logic [ENV_BITS-1:0] env_s,
    input  logic [ENV_BITS-1:0] env_m,
    input  logic                ev_valid,
    input  logic [1:0]          ev_typ,
    input  logic [IDX_W-1:0]    ev_a,
    input  logic [IDX_W-1:0]    ev_b,
    // per-event result (for test and logging)
    output logic                res_valid,
    output logic [1:0]          res_typ,
    output logic [ENV_BITS-1:0] res_mM,
    output logic [ENV_BITS-1:0] res_mS,
    // record features
    output logic [ENV_BITS-1:0] EsE, EdE, EsS,
    output logic [7:0]          nS, nD, nMur,
    output logic                busy
);
    localparam int AW = $clog2(DEPTH);

    (* ram_style = "block" *) logic [CUM_W-1:0] bufM [0:DEPTH-1];
    (* ram_style = "block" *) logic [CUM_W-1:0] bufS [0:DEPTH-1];
    logic [AW-1:0]    kc, raddr;
    logic [CUM_W-1:0] cumM, cumS, rdM, rdS;

    wire [CUM_W-1:0] cumM_n = cumM + env_m;
    wire [CUM_W-1:0] cumS_n = cumS + env_s;
    wire [AW-1:0]    kc_n   = kc + 1'b1;

    initial for (int i = 0; i < DEPTH; i++) begin bufM[i] = '0; bufS[i] = '0; end

    always_ff @(posedge clk) begin                    // simple dual-port RAM
        if (env_valid && !rst) begin
            bufM[kc_n] <= cumM_n;
            bufS[kc_n] <= cumS_n;
        end
        rdM <= bufM[raddr];
        rdS <= bufS[raddr];
    end

    always_ff @(posedge clk) begin
        if (rst) begin kc <= '0; cumM <= '0; cumS <= '0; end
        else if (env_valid) begin kc <= kc_n; cumM <= cumM_n; cumS <= cumS_n; end
    end

    // ---- event processing ----
    typedef enum logic [2:0] {S_IDLE, S_R1, S_R2, S_R3, S_DIV, S_UPD} st_t;
    st_t st;
    logic [1:0]       l_typ;
    logic [IDX_W-1:0] l_a, l_b;
    logic [CUM_W-1:0] cbM, cbS;
    logic [CUM_W-1:0] nqM, nqS, remM, remS, quoM, quoS;
    logic [IDX_W-1:0] den;
    logic [5:0]       dcnt;

    wire [CUM_W-1:0] den_x   = CUM_W'(den);
    wire [CUM_W-1:0] remM_sh = {remM[CUM_W-2:0], nqM[CUM_W-1]};
    wire [CUM_W-1:0] remS_sh = {remS[CUM_W-2:0], nqS[CUM_W-1]};
    wire             geM     = remM_sh >= den_x;
    wire             geS     = remS_sh >= den_x;
    wire [CUM_W-1:0] quoM_n  = {quoM[CUM_W-2:0], geM};
    wire [CUM_W-1:0] quoS_n  = {quoS[CUM_W-2:0], geS};

    logic [ENV_BITS-1:0] mM, mS;
    wire signed [ENV_BITS+1:0] dE  = $signed({2'b0, mM}) - $signed({2'b0, EsE});
    wire signed [ENV_BITS+1:0] dSS = $signed({2'b0, mS}) - $signed({2'b0, EsS});
    wire signed [ENV_BITS+1:0] dD  = $signed({2'b0, mM}) - $signed({2'b0, EdE});
    wire [ENV_BITS-1:0] EsE_n = (nS == 0) ? mM : ENV_BITS'($signed({2'b0, EsE}) + (dE  >>> AGGSHIFT));
    wire [ENV_BITS-1:0] EsS_n = (nS == 0) ? mS : ENV_BITS'($signed({2'b0, EsS}) + (dSS >>> AGGSHIFT));
    wire [ENV_BITS-1:0] EdE_n = (nD == 0) ? mM : ENV_BITS'($signed({2'b0, EdE}) + (dD  >>> AGGSHIFT));
    wire [ENV_BITS+7:0] murL  = mM  * MURDEN;
    wire [ENV_BITS+7:0] murR  = EdE * MURNUM;

    assign busy = (st != S_IDLE);

    always_ff @(posedge clk) begin
        res_valid <= 1'b0;
        if (rst) begin
            st <= S_IDLE; raddr <= '0;
            EsE <= '0; EdE <= '0; EsS <= '0; nS <= '0; nD <= '0; nMur <= '0;
            mM <= '0; mS <= '0;
        end else begin
            case (st)
                S_IDLE: if (ev_valid && ev_typ != 2'd0) begin
                    l_typ <= ev_typ;  l_a <= ev_a;  l_b <= ev_b;
                    raddr <= ev_b[AW-1:0];
                    st <= S_R1;
                end
                S_R1: begin raddr <= AW'(l_a - 1'b1); st <= S_R2; end
                S_R2: begin cbM <= rdM; cbS <= rdS;    st <= S_R3; end
                S_R3: begin
                    nqM <= cbM - rdM;  nqS <= cbS - rdS;
                    den <= l_b - l_a + 1'b1;
                    remM <= '0; remS <= '0; quoM <= '0; quoS <= '0; dcnt <= '0;
                    st <= S_DIV;
                end
                S_DIV: begin                                   // restoring division, 1 cycle per bit
                    remM <= geM ? remM_sh - den_x : remM_sh;
                    remS <= geS ? remS_sh - den_x : remS_sh;
                    quoM <= quoM_n;  quoS <= quoS_n;
                    nqM  <= nqM << 1; nqS <= nqS << 1;
                    dcnt <= dcnt + 1'b1;
                    if (dcnt == CUM_W-1) begin
                        mM <= ENV_BITS'(quoM_n);  mS <= ENV_BITS'(quoS_n);
                        st <= S_UPD;
                    end
                end
                S_UPD: begin
                    if (l_typ == 2'd1) begin
                        if (nD != 0 && murL > murR) nMur <= nMur + 1'b1;
                        EsE <= EsE_n;  EsS <= EsS_n;  nS <= nS + 1'b1;
                    end else begin
                        EdE <= EdE_n;  nD <= nD + 1'b1;
                    end
                    res_valid <= 1'b1;  res_typ <= l_typ;  res_mM <= mM;  res_mS <= mS;
                    st <= S_IDLE;
                end
                default: st <= S_IDLE;
            endcase
        end
    end
endmodule
