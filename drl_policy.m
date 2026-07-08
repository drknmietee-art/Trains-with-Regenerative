function a = drl_policy(s_idx, Q, p)
%DRL_POLICY  Greedy action from the trained Q-table (mid action if untrained).
if isempty(Q)
    a = round((p.drl.nAct+1)/2);  return;
end
[~, a] = max(Q(s_idx,:));
end
