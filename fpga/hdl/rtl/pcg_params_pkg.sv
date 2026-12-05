// ============================================================
// OTOMATIK URETILDI: MATLAB pcg_export_hardware.m  -- ELLE DUZENLEMEYIN
// Source: config/pcg_config.m | date 2026-11-23 18:33
// ============================================================
package pcg_params_pkg;
  // ---- sampling / measurement ----
  localparam int CLK_HZ     = 100000000;
  localparam int FS         = 2000;   // Hz
  localparam int N_MEASURE  = 16000;   // samples per measurement
  localparam int IGNORE_S   = 2;   // s
  localparam int ADC_BITS   = 12;
  localparam int N_VOTE     = 3;   // measurements in the majority vote
  localparam int FALLBACK   = 1;   // 1: decide even with poor segmentation (low_conf)
  // ---- FIR / envelope ----
  localparam int TAPS       = 129;
  localparam int FIR_SHIFT  = 12;
  localparam int ENV_W      = 100;
  localparam int ENV_SHIFT  = 4;
  // ---- peak tracking / segmentation ----
  localparam int SKIP       = 1000;
  localparam int M          = 440;
  localparam int MARG       = 200;
  localparam int MINLEN     = 80;
  localparam int SYSMIN     = 200;
  localparam int SYSMAX     = 1000;
  localparam int DIAMAX     = 2400;
  localparam int SPLIT0     = 720;
  localparam int DECSHIFT   = 8;
  localparam int THRNUM     = 13;
  localparam int THRSHIFT   = 5;
  localparam int PKSHIFT    = 2;
  localparam int AGGSHIFT   = 3;
  localparam int MURNUM     = 3;
  localparam int MURDEN     = 2;
  localparam int MINSYS     = 2;
  localparam int MINDIA     = 2;
  // ---- decision tree (feature: 1 R_sd=EsE/EdE, 2 R_sp=EsE/pkMean, 3 R_ss=EsE/EsS, 4 R_mf=nMur/nS) ----
  //      node: num*2^THR_FRAC < den*K  ->  LEFT, else RIGHT; FEAT=0 means leaf (CLS)
  localparam int THR_FRAC   = 16;
  localparam int TREE_N     = 5;
  localparam int TREE_FEAT  [0:TREE_N-1] = '{1, 0, 2, 0, 0};
  localparam longint TREE_K [0:TREE_N-1] = '{58839, 0, 1948, 0, 0};
  localparam int TREE_LEFT  [0:TREE_N-1] = '{1, 0, 3, 0, 0};
  localparam int TREE_RIGHT [0:TREE_N-1] = '{2, 0, 4, 0, 0};
  localparam int TREE_CLS   [0:TREE_N-1] = '{0, 0, 0, 0, 1};
endpackage
