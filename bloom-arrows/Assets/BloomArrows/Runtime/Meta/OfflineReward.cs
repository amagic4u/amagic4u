using System;

namespace BloomArrows.Meta
{
    public readonly struct OfflineRewardResult
    {
        public readonly int ElapsedMinutes;
        public readonly bool Capped;
        public readonly bool ClockRewound;
        public readonly int Seeds;
        public OfflineRewardResult(int elapsed, bool capped, bool rewound, int seeds)
        { ElapsedMinutes = elapsed; Capped = capped; ClockRewound = rewound; Seeds = seeds; }
    }

    /// Local replacement for the server-side sp_claim_offline_reward: 720 min cap, clock rewind => 0 reward.
    public static class OfflineReward
    {
        public const int CapMinutes = 720;
        public const int MinMinutes = 5;
        public const int SeedsPerHour = 2; // [추정]

        public static OfflineRewardResult Calculate(DateTime lastLogoutUtc, DateTime nowUtc)
        {
            if (nowUtc < lastLogoutUtc) return new OfflineRewardResult(0, false, true, 0);
            double raw = (nowUtc - lastLogoutUtc).TotalMinutes;
            bool capped = raw > CapMinutes;
            int minutes = (int)Math.Min(raw, CapMinutes);
            if (minutes < MinMinutes) return new OfflineRewardResult(minutes, false, false, 0);
            return new OfflineRewardResult(minutes, capped, false, minutes * SeedsPerHour / 60);
        }
    }
}
