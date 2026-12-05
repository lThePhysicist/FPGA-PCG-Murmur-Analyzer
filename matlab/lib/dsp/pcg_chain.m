function R = pcg_chain(xq, F, P, keepTraces)
%PCG_CHAIN  BIT-EXACT golden model of the hardware (integer, causal, sample by sample).
%   R = pcg_chain(xq, F, P)        xq: ADC code - 2048 (integer, [-2048, 2047])
%   R = pcg_chain(xq, F, P, true)  also returns internal signals (for golden files)
%
%   Each step maps 1:1 to a Verilog module:
%     fir_seq     : y  = floor( sum(q[k]*x[n-k]) / 2^fir_shift )
%     env_ma      : e  = floor( sum_{W}|y| / 2^env_shift )
%     peak_track  : decaying peak reference, adaptive threshold, systole/diastole events
%     window_acc  : window means from cumulative sums, exponential averages
%   All divisions are by powers of two -> floor() == arithmetic right shift.

if nargin < 4, keepTraces = false; end
xq = double(xq(:));
xq = xq(1:min(end, P.n_measure));

% ---- FIR + envelope (bit-exact) ----
yS = floor(filter(F.qS, 1, xq) / 2^P.fir_shift);
yM = floor(filter(F.qM, 1, xq) / 2^P.fir_shift);
eS = floor(filter(ones(P.W,1), 1, abs(yS)) / 2^P.env_shift);
eM = floor(filter(ones(P.W,1), 1, abs(yM)) / 2^P.env_shift);
cumM = [0; cumsum(eM)];          % cumM(i+1) = eM(1)+...+eM(i)
cumS = [0; cumsum(eS)];

% ---- state variables (hardware registers) ----
pkref = 0; candVal = 0; candIdx = 0; inCand = false; lastIdx = 0;
gapSum = 0; gapCnt = 0; havePk = false; pkMean = 0; nPk = 0;
nS = 0; nD = 0; nMur = 0; EsE = 0; EdE = 0; EsS = 0;
SsE = 0; SdE = 0; SsS = 0; SdS = 0; SpK = 0;   % plain sums
ev = zeros(0, 10);               % [idx typ a b meanM meanS EsE EdE EsS pkMean]

for k = 1:numel(eS)
    e = eS(k);
    decayed = pkref - floor(pkref / 2^P.decShift);
    pkref = max(e, decayed);
    if k <= P.skip, continue; end
    thr = floor(pkref * P.thrNum / 2^P.thrShift);
    if e > thr
        if ~inCand || e > candVal, candVal = e; candIdx = k; end
        inCand = true;
    elseif inCand
        inCand = false;
        gap = candIdx - lastIdx;
        % refractory: fixed floor M + (optional) adaptive part. With Madapt > 0 a
        % peak can't come before Madapt/8 of the mean peak interval (no divide:
        % gap*8*gapCnt >= Madapt*gapSum). Fast hearts (children, exercise) don't lose S2.
        ad = isfield(P, 'Madapt') && P.Madapt > 0 && gapCnt > 0;
        if lastIdx == 0 || (gap >= P.M && (~ad || gap * 8 * gapCnt >= P.Madapt * gapSum))
            % --- peak confirmed ---
            if havePk, pkMean = pkMean + floor((candVal - pkMean) / 2^P.pkShift);
            else,      pkMean = candVal; end
            havePk = true;  nPk = nPk + 1;  SpK = SpK + candVal;
            typ = 0; a = 0; b = 0; mM = 0; mS = 0;
            if lastIdx ~= 0
                a = lastIdx + P.marg;  b = candIdx - P.marg;
                if gapCnt == 0, isSys = gap < P.split0;
                else,           isSys = gap * gapCnt < gapSum; end
                if b - a >= P.minLen
                    if isSys && gap >= P.sysMin && gap <= P.sysMax, typ = 1;
                    elseif ~isSys && gap <= P.diaMax,               typ = 2; end
                end
                gapSum = gapSum + gap;  gapCnt = gapCnt + 1;
            end
            if typ > 0
                len = b - a + 1;
                mM = floor((cumM(b+1) - cumM(a)) / len);
                mS = floor((cumS(b+1) - cumS(a)) / len);
                if typ == 1
                    SsE = SsE + mM;  SsS = SsS + mS;
                    if nD > 0 && mM * P.murDen > EdE * P.murNum, nMur = nMur + 1; end
                    if nS == 0, EsE = mM; EsS = mS;
                    else
                        EsE = EsE + floor((mM - EsE) / 2^P.aggShift);
                        EsS = EsS + floor((mS - EsS) / 2^P.aggShift);
                    end
                    nS = nS + 1;
                else
                    SdE = SdE + mM;  SdS = SdS + mS;
                    if nD == 0, EdE = mM;
                    else,       EdE = EdE + floor((mM - EdE) / 2^P.aggShift); end
                    nD = nD + 1;
                end
            end
            ev(end+1, :) = [candIdx typ a b mM mS EsE EdE EsS pkMean]; %#ok<AGROW>
            lastIdx = candIdx;
        end
    end
end

R.valid  = nS >= P.minSys && nD >= P.minDia;
R.EsE = EsE; R.EdE = EdE; R.EsS = EsS; R.pkMean = pkMean;
R.SsE = SsE; R.SdE = SdE; R.SsS = SsS; R.SdS = SdS; R.SpK = SpK;
R.nS = nS; R.nD = nD; R.nMur = nMur; R.nPk = nPk;
% Heart rate: consecutive S1/S2 intervals, systole+diastole = one beat
%   BPM = floor( 60*fs*gapCnt / (2*gapSum) )   (same integer division as bpm_calc.sv)
R.gapSum = gapSum; R.gapCnt = gapCnt;
if gapCnt >= 2, R.bpm = floor((60 * P.fs / 2) * gapCnt / gapSum); else, R.bpm = 0; end
R.events = ev;
R.n = numel(xq);
R.maxAbsAcc = max(abs([filter(F.qS,1,xq); filter(F.qM,1,xq)]));
R.maxEnv = max([eS; eM]);
R.maxCum = max(cumM(end), cumS(end));
if keepTraces
    R.xq = xq; R.yS = yS; R.yM = yM; R.eS = eS; R.eM = eM;
end
end
