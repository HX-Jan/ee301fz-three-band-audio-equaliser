function [samples,scale]=eq_protect(raw,mode,limit)
%EQ_PROTECT Use the same gain for all synchronized columns of a comparison.
validateattributes(raw,{'double'},{'2d','nonempty','finite','real'});
validateattributes(limit,{'double'},{'scalar','positive','<=',1});
switch mode
    case 'limit'
        scale=min(1,limit/max(realmin,max(abs(raw),[],'all')));
        samples=scale*raw;
    case 'clip'
        scale=1;
        samples=min(max(raw,-1),1);
    otherwise
        error('EQ:BadProtection','Expected limit or clip.');
end
end
