using System;
using BloomArrows.Meta;
using BloomArrows.Puzzle;
using NUnit.Framework;

namespace BloomArrows.Tests
{
    public class SessionAndMetaTests
    {
        private static Vec2I V(int x, int y) => new Vec2I(x, y);

        private static PuzzleSession NewSession(int moves, int target, ObjectiveType type = ObjectiveType.CollectColor)
        {
            var b = new PuzzleBoard(4, 4);
            for (int x = 0; x < 4; x++) for (int y = 0; y < 4; y++) b.Set(V(x, y), ArrowTileData.Arrow(0));
            return new PuzzleSession(b, new Objective { Type = type, TargetColorId = 0, TargetCount = target },
                moves, new TileSpawnConfig { ColorCount = 1 }, new Random(3));
        }

        [Test] public void Invalid_Path_Is_Soft_Fail_No_Move_No_Combo_Change()
        {
            var s = NewSession(5, 100);
            var r = s.TryApplyPath(new[] { V(0, 0), V(1, 0) });
            Assert.IsFalse(r.Applied);
            Assert.AreEqual(5, s.MovesLeft);
            Assert.AreEqual(0, s.Combo.Combo);
        }

        [Test] public void Valid_Path_Consumes_Move_Scores_And_Refills_Without_Obstacles()
        {
            var s = NewSession(5, 100);
            var r = s.TryApplyPath(new[] { V(0, 0), V(1, 0), V(2, 0) });
            Assert.IsTrue(r.Applied);
            Assert.AreEqual(4, s.MovesLeft);
            Assert.AreEqual(3, r.RemovedCount);
            Assert.AreEqual(3, s.Collected);
            for (int x = 0; x < 4; x++) for (int y = 0; y < 4; y++)
            {
                Assert.AreNotEqual(TileType.Empty, s.Board.Get(V(x, y)).Type);
                Assert.AreEqual(Obstacle.None, s.Board.Get(V(x, y)).Obstacle);
            }
        }

        [Test] public void Clear_And_Fail_And_Revive()
        {
            var win = NewSession(3, 3);
            Assert.AreEqual(SessionState.Cleared, win.TryApplyPath(new[] { V(0, 0), V(1, 0), V(2, 0) }).State);

            var lose = NewSession(1, 999);
            Assert.AreEqual(SessionState.Failed, lose.TryApplyPath(new[] { V(0, 0), V(1, 0), V(2, 0) }).State);
            Assert.IsTrue(lose.TryRevive(3));
            Assert.AreEqual(SessionState.InProgress, lose.State);
            Assert.AreEqual(3, lose.MovesLeft);
            Assert.IsFalse(NewSession(3, 3).TryRevive(3), "cannot revive a running session");
        }

        [Test] public void Ice_Takes_Durability_Hits()
        {
            var s = NewSession(5, 999);
            var t = s.Board.Get(V(1, 0)); t.Obstacle = Obstacle.Ice; t.ObstacleDurability = 2;
            s.TryApplyPath(new[] { V(0, 0), V(1, 0), V(2, 0) });
            Assert.AreEqual(1, s.Board.Get(V(1, 0)).ObstacleDurability);
            Assert.AreEqual(Obstacle.Ice, s.Board.Get(V(1, 0)).Obstacle);
        }

        [Test] public void Combo_Builds_On_Long_Paths_And_Resets_On_Minimal()
        {
            var c = new ComboSystem();
            Assert.AreEqual(1.1, c.RegisterSuccess(4), 1e-9);
            Assert.AreEqual(1.2, c.RegisterSuccess(5), 1e-9);
            Assert.AreEqual(1.0, c.RegisterSuccess(3), 1e-9);
            for (int i = 0; i < 30; i++) c.RegisterSuccess(6);
            Assert.AreEqual(2.0, ComboSystem.MultiplierFor(c.Combo), 1e-9);
            Assert.AreEqual(BloomTier.FullBloom, ComboSystem.TierFor(8));
            Assert.AreEqual(BloomTier.Bloom, ComboSystem.TierFor(5));
            Assert.AreEqual(BloomTier.None, ComboSystem.TierFor(4));
        }

        [Test] public void Offline_Reward_Cap_MinThreshold_And_Clock_Rewind()
        {
            var t0 = new DateTime(2026, 1, 1, 0, 0, 0, DateTimeKind.Utc);
            Assert.AreEqual(0, OfflineReward.Calculate(t0, t0.AddMinutes(4)).Seeds);
            Assert.AreEqual(2, OfflineReward.Calculate(t0, t0.AddMinutes(60)).Seeds);
            var capped = OfflineReward.Calculate(t0, t0.AddDays(5));
            Assert.IsTrue(capped.Capped);
            Assert.AreEqual(720, capped.ElapsedMinutes);
            Assert.AreEqual(24, capped.Seeds);
            var rewound = OfflineReward.Calculate(t0, t0.AddHours(-3));
            Assert.IsTrue(rewound.ClockRewound);
            Assert.AreEqual(0, rewound.Seeds);
        }

        [Test] public void AdPolicy_Gates_Caps_Cooldown_Attempt_And_Day_Rollover()
        {
            var now = new DateTime(2026, 1, 1, 10, 0, 0, DateTimeKind.Utc);
            var p = new AdPolicy(() => now);
            Assert.AreEqual(AdDenyReason.TutorialGate, p.CanOffer(AdPlacement.DoubleReward, 3).Reason);
            Assert.IsTrue(p.CanOffer(AdPlacement.DoubleReward, 5, "a1").Allowed);
            p.RecordWatched(AdPlacement.DoubleReward, "a1");
            Assert.AreEqual(AdDenyReason.PerAttemptLimit, p.CanOffer(AdPlacement.DoubleReward, 5, "a1").Reason);
            Assert.IsTrue(p.CanOffer(AdPlacement.DoubleReward, 5, "a2").Allowed);

            p.RecordWatched(AdPlacement.Hint);
            Assert.AreEqual(AdDenyReason.Cooldown, p.CanOffer(AdPlacement.Hint, 10).Reason);
            now = now.AddSeconds(31);
            Assert.IsTrue(p.CanOffer(AdPlacement.Hint, 10).Allowed);
            for (int i = 0; i < 4; i++) { now = now.AddMinutes(1); p.RecordWatched(AdPlacement.Hint); }
            now = now.AddMinutes(1);
            Assert.AreEqual(AdDenyReason.DailyCap, p.CanOffer(AdPlacement.Hint, 10).Reason);
            now = now.AddDays(1);
            Assert.IsTrue(p.CanOffer(AdPlacement.Hint, 10).Allowed);

            p.AdsRemoved = true;
            Assert.AreEqual(AdDenyReason.AdsRemoved, p.CanOffer(AdPlacement.Hint, 10).Reason);
        }

        [Test] public void Rewound_Clock_Does_Not_Bypass_Cooldown()
        {
            var now = new DateTime(2026, 1, 1, 10, 0, 0, DateTimeKind.Utc);
            var p = new AdPolicy(() => now);
            p.RecordWatched(AdPlacement.DailyBox);
            now = now.AddMinutes(-30);
            Assert.AreEqual(AdDenyReason.Cooldown, p.CanOffer(AdPlacement.DailyBox, 10).Reason);
        }
    }
}
