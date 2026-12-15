function h = combined_fir(bank,gainDb)
%COMBINED_FIR Fold three wet paths into one causal impulse response.
h = bank.delta + [bank.low bank.mid bank.high]*(10.^(gainDb(:)/20)-1);
end
