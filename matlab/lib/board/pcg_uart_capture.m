function C = pcg_uart_capture(port, P, outName)
%PCG_UART_CAPTURE  Receive one measurement from the Basys3 (SW0 on) over UART and verify it.
%   C = pcg_uart_capture("/dev/ttyUSB1", pcg_config())    % receive only (Windows: "COM5")
%   C = pcg_uart_capture("/dev/ttyUSB1", P, "p01_m1")      % also save to results/captures
%   Call this before pressing BTNU on the board.
%
%   Frame (data_logger.sv): sample = [10 k11..k6][00 k5..k0], end 0xFF 0xFF,
%   summary = "F,v,EsE,EdE,EsS,pkMean,nS,nD,nMur,alarm" (hex).
%   Returns: C.code (12-bit raw), C.xq (code-2048), C.board (board features),
%          C.matlab (golden model on the same samples), C.match (bit-exact?)
if nargin < 3, outName = ""; end
s = serialport(port, 115200, 'Timeout', 25);
flush(s);
fprintf('Waiting... press BTNU on the board (2 s settle + %d s measurement)\n', P.measure_s);
buf = uint8([]);  t0 = tic;
while toc(t0) < 30
    n = s.NumBytesAvailable;
    if n > 0, buf = [buf; read(s, n, 'uint8')']; end %#ok<AGROW>
    k = find(buf(1:end-1) == 255 & buf(2:end) == 255, 1);
    if ~isempty(k) && any(buf(k+2:end) == 10), break; end
    pause(0.05);
end
clear s
k = find(buf(1:end-1) == 255 & buf(2:end) == 255, 1);
assert(~isempty(k), 'No end marker (FF FF). Is SW0 on, is the port right?');
raw = buf(1:k-1);
st = find(bitand(raw, 192) == 128, 1);           % align to the first sample byte
raw = raw(st:end);  raw = raw(1:2*floor(numel(raw)/2));
hi = double(bitand(raw(1:2:end), 63));  lo = double(bitand(raw(2:2:end), 63));
C.code = hi * 64 + lo;
C.xq = C.code - 2048;
line = strtrim(char(buf(k+2:end))');
f = split(string(line), ',');
C.board = struct('valid', hex2dec(f(2)), 'EsE', hex2dec(f(3)), 'EdE', hex2dec(f(4)), ...
    'EsS', hex2dec(f(5)), 'pkMean', hex2dec(f(6)), 'nS', hex2dec(f(7)), 'nD', hex2dec(f(8)), ...
    'nMur', hex2dec(f(9)), 'alarm', hex2dec(extractBefore(f(10) + " ", " ")));
F = pcg_design_filters(P);
R = pcg_chain(C.xq, F, P);
C.matlab = R;
C.match = R.EsE == C.board.EsE && R.EdE == C.board.EdE && R.pkMean == C.board.pkMean && ...
          R.nS == C.board.nS && R.nD == C.board.nD;
C.quality = pcg_capture_check(C, P);
fprintf('Samples: %d | board: v=%d EsE=%d EdE=%d pk=%d alarm=%d | matches MATLAB: %d\n', ...
    numel(C.code), C.board.valid, C.board.EsE, C.board.EdE, C.board.pkMean, C.board.alarm, C.match);
if strlength(outName) > 0
    d = P.capture_dir;  if ~isfolder(d), mkdir(d); end
    audiowrite(fullfile(d, outName + ".wav"), C.xq / 2048, P.fs);
    save(fullfile(d, outName + ".mat"), 'C');
    fprintf('Saved: %s\n', fullfile(d, outName + ".wav"));
end
end
