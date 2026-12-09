using System;
using System.Collections.Generic;

namespace BloomArrows.Meta
{
    public enum AdPlacement { DoubleReward, ReviveMoves, Hint, GardenBoost, DailyBox, OfflineDouble }
    public enum AdDenyReason { None, AdsRemoved, TutorialGate, NotReady, PerAttemptLimit, DailyCap, Cooldown }

    public readonly struct AdDecision
    {
        public readonly bool Allowed;
        public readonly AdDenyReason Reason;
        public AdDecision(bool allowed, AdDenyReason reason) { Allowed = allowed; Reason = reason; }
    }

    [Serializable]
    public sealed class AdPolicyState
    {
        public string DayKey = "";
        public Dictionary<string, int> DailyCounts = new Dictionary<string, int>();
        public Dictionary<string, long> LastWatchedTicks = new Dictionary<string, long>();
    }

    /// Opt-in rewarded ads only. Caller shows the button iff CanOffer().Allowed AND the SDK reports an ad is loaded.
    public sealed class AdPolicy
    {
        public const int FirstAdLevel = 6; // levels 1-5: no offers [제안]
        public sealed class Rule { public int DailyCap; public int CooldownSeconds; public bool OncePerAttempt; }

        public static readonly Dictionary<AdPlacement, Rule> DefaultRules = new Dictionary<AdPlacement, Rule>
        {
            { AdPlacement.DoubleReward, new Rule { DailyCap = 30, CooldownSeconds = 0,  OncePerAttempt = true  } },
            { AdPlacement.ReviveMoves,  new Rule { DailyCap = 15, CooldownSeconds = 0,  OncePerAttempt = true  } },
            { AdPlacement.Hint,         new Rule { DailyCap = 5,  CooldownSeconds = 30, OncePerAttempt = false } },
            { AdPlacement.GardenBoost,  new Rule { DailyCap = 9,  CooldownSeconds = 60, OncePerAttempt = false } },
            { AdPlacement.DailyBox,     new Rule { DailyCap = 3,  CooldownSeconds = 3600, OncePerAttempt = false } },
            { AdPlacement.OfflineDouble,new Rule { DailyCap = 3,  CooldownSeconds = 0,  OncePerAttempt = true  } },
        };

        private readonly Func<DateTime> _utcNow;
        private readonly Dictionary<AdPlacement, Rule> _rules;
        private readonly HashSet<string> _attemptUsed = new HashSet<string>();
        public AdPolicyState State { get; }
        public bool AdsRemoved { get; set; }

        public AdPolicy(Func<DateTime> utcNow, AdPolicyState state = null, Dictionary<AdPlacement, Rule> rules = null)
        {
            _utcNow = utcNow ?? throw new ArgumentNullException(nameof(utcNow));
            State = state ?? new AdPolicyState();
            _rules = rules ?? DefaultRules;
        }

        private void RollDay()
        {
            string key = _utcNow().ToString("yyyy-MM-dd");
            if (State.DayKey == key) return;
            State.DayKey = key;
            State.DailyCounts.Clear();
        }

        public AdDecision CanOffer(AdPlacement p, int highestLevelCleared, string attemptId = null)
        {
            if (AdsRemoved) return new AdDecision(false, AdDenyReason.AdsRemoved);
            if (highestLevelCleared + 1 < FirstAdLevel) return new AdDecision(false, AdDenyReason.TutorialGate);
            RollDay();
            var rule = _rules[p];
            string k = p.ToString();
            if (rule.OncePerAttempt && attemptId != null && _attemptUsed.Contains(k + "|" + attemptId))
                return new AdDecision(false, AdDenyReason.PerAttemptLimit);
            State.DailyCounts.TryGetValue(k, out int n);
            if (n >= rule.DailyCap) return new AdDecision(false, AdDenyReason.DailyCap);
            if (rule.CooldownSeconds > 0 && State.LastWatchedTicks.TryGetValue(k, out long last))
            {
                var elapsed = _utcNow() - new DateTime(last, DateTimeKind.Utc);
                // A rewound clock (negative elapsed) keeps the cooldown active.
                if (elapsed.TotalSeconds < rule.CooldownSeconds) return new AdDecision(false, AdDenyReason.Cooldown);
            }
            return new AdDecision(true, AdDenyReason.None);
        }

        /// Call ONLY after the SDK reports the reward was earned.
        public void RecordWatched(AdPlacement p, string attemptId = null)
        {
            RollDay();
            string k = p.ToString();
            State.DailyCounts.TryGetValue(k, out int n);
            State.DailyCounts[k] = n + 1;
            State.LastWatchedTicks[k] = _utcNow().Ticks;
            if (attemptId != null) _attemptUsed.Add(k + "|" + attemptId);
        }
    }
}
