function applied = td3FilterAction(requested,previous,alpha)
% In rad, BEFORE taskStep clips and checks safety. previous is state.previous (obs 14:20).
% An explicit bypass preserves the original value, type and shape when the filter is off.
applied = requested;
if alpha<1
    applied = alpha*requested+(1-alpha)*previous;
end
end
