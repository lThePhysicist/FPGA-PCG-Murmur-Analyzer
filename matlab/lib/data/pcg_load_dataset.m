function D = pcg_load_dataset(P)
%PCG_LOAD_DATASET  PhysioNet/CinC 2016 training-b labels + patient IDs.
%   D: table  rec | label (1 systolic murmur, 0 none) | group | subject
%   Groups used: pos_systolic, neg_normal, neg_abnormal_no_murmur.
%   Diastolic (11) and uncertain (5) records are excluded.
%   subject: "Subject ID" from the Online Appendix. Records of the same patient
%   never end up on both the training and the test side of a CV split.

T = readtable(P.label_csv, 'TextType', 'string');
keep = ismember(T.group, ["pos_systolic", "neg_normal", "neg_abnormal_no_murmur"]);
T = T(keep, :);

opts = detectImportOptions(P.appendix_csv, 'VariableNamingRule', 'preserve');
A = readtable(P.appendix_csv, opts);
recA = string(A.("Challenge record name"));
subA = string(A.("Subject ID"));

[tf, loc] = ismember(T.rec, recA);
assert(all(tf), 'Subject ID not found for some records');

D = table();
D.rec     = T.rec;
D.label   = double(T.group == "pos_systolic");
D.group   = T.group;
D.subject = subA(loc);
D.wav     = fullfile(P.wav_dir, D.rec + ".wav");
end
