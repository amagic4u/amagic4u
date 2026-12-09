using System;
using System.Collections.Generic;
using BloomArrows.Puzzle;
using NUnit.Framework;

namespace BloomArrows.Tests
{
    public class PuzzleRuleTests
    {
        private static Vec2I V(int x, int y) => new Vec2I(x, y);

        private static PuzzleBoard Row(params int[] colors)
        {
            var b = new PuzzleBoard(colors.Length, 1);
            for (int i = 0; i < colors.Length; i++) b.Set(V(i, 0), ArrowTileData.Arrow(colors[i]));
            return b;
        }

        [Test] public void Valid_Straight_Path()
            => Assert.AreEqual(PathResult.Valid, PathConnectionModule.ValidatePath(Row(1, 1, 1), new[] { V(0, 0), V(1, 0), V(2, 0) }));

        [Test] public void Too_Short_Rejected()
            => Assert.AreEqual(PathResult.TooShort, PathConnectionModule.ValidatePath(Row(1, 1, 1), new[] { V(0, 0), V(1, 0) }));

        [Test] public void Color_Mismatch()
            => Assert.AreEqual(PathResult.ColorMismatch, PathConnectionModule.ValidatePath(Row(1, 2, 1), new[] { V(0, 0), V(1, 0), V(2, 0) }));

        [Test] public void Rainbow_Is_Wildcard()
        {
            var b = Row(1, 1, 1);
            b.Set(V(1, 0), ArrowTileData.Of(TileType.Rainbow));
            Assert.AreEqual(PathResult.Valid, PathConnectionModule.ValidatePath(b, new[] { V(0, 0), V(1, 0), V(2, 0) }));
        }

        [Test] public void Not_Adjacent_And_Revisit_And_Bounds()
        {
            var b = Row(1, 1, 1, 1);
            Assert.AreEqual(PathResult.NotConnected, PathConnectionModule.ValidatePath(b, new[] { V(0, 0), V(2, 0), V(3, 0) }));
            Assert.AreEqual(PathResult.Revisit, PathConnectionModule.ValidatePath(b, new[] { V(0, 0), V(1, 0), V(0, 0) }));
            Assert.AreEqual(PathResult.OutOfBounds, PathConnectionModule.ValidatePath(b, new[] { V(3, 0), V(4, 0), V(5, 0) }));
            Assert.AreEqual(PathResult.Empty, PathConnectionModule.ValidatePath(b, new List<Vec2I>()));
        }

        [Test] public void Thorn_Blocks_Path()
        {
            var b = Row(1, 1, 1);
            b.Get(V(1, 0)).Obstacle = Obstacle.Thorn;
            Assert.AreEqual(PathResult.ThornBlocked, PathConnectionModule.ValidatePath(b, new[] { V(0, 0), V(1, 0), V(2, 0) }));
        }

        [Test] public void Jump_Allows_Two_Cell_Straight_Step_Only_After_Jump()
        {
            var b = Row(1, 1, 1, 1);
            b.Set(V(0, 0), ArrowTileData.Of(TileType.Jump));
            Assert.AreEqual(PathResult.Valid, PathConnectionModule.ValidatePath(b, new[] { V(0, 0), V(2, 0), V(3, 0) }));
            var b2 = Row(1, 1, 1, 1);
            Assert.AreEqual(PathResult.NotConnected, PathConnectionModule.ValidatePath(b2, new[] { V(0, 0), V(2, 0), V(3, 0) }));
        }

        [Test] public void Portal_Connects_Only_To_Same_Pair()
        {
            var b = new PuzzleBoard(5, 1);
            b.Set(V(0, 0), ArrowTileData.Arrow(1));
            b.Set(V(1, 0), ArrowTileData.Portal(7));
            b.Set(V(2, 0), ArrowTileData.Portal(9));
            b.Set(V(3, 0), ArrowTileData.Portal(7));
            b.Set(V(4, 0), ArrowTileData.Arrow(1));
            Assert.AreEqual(PathResult.Valid, PathConnectionModule.ValidatePath(b, new[] { V(0, 0), V(1, 0), V(3, 0), V(4, 0) }));
            Assert.AreEqual(PathResult.NotConnected, PathConnectionModule.ValidatePath(b, new[] { V(0, 0), V(1, 0), V(4, 0) }));
        }

        [Test] public void Bomb_Clears_3x3_And_Chains()
        {
            var b = new PuzzleBoard(5, 3);
            for (int x = 0; x < 5; x++) for (int y = 0; y < 3; y++) b.Set(V(x, y), ArrowTileData.Arrow(2));
            b.Set(V(1, 1), ArrowTileData.Of(TileType.Bomb));
            b.Set(V(2, 1), ArrowTileData.Of(TileType.Bomb)); // inside first blast, chains
            b.Set(V(3, 1), ArrowTileData.Of(TileType.Bomb)); // inside second blast, reaches x=4
            var fx = PathConnectionModule.ResolveEffects(b, new[] { V(1, 1), V(1, 0), V(0, 0) });
            Assert.IsTrue(fx.Removed.Contains(V(4, 2)), "chain should reach the far corner");
            Assert.IsFalse(fx.Truncated);
        }

        [Test] public void Rainbow_Clears_Path_Color()
        {
            var b = new PuzzleBoard(3, 2);
            b.Set(V(0, 0), ArrowTileData.Arrow(1)); b.Set(V(1, 0), ArrowTileData.Of(TileType.Rainbow)); b.Set(V(2, 0), ArrowTileData.Arrow(1));
            b.Set(V(0, 1), ArrowTileData.Arrow(2)); b.Set(V(1, 1), ArrowTileData.Arrow(1)); b.Set(V(2, 1), ArrowTileData.Arrow(2));
            var fx = PathConnectionModule.ResolveEffects(b, new[] { V(0, 0), V(1, 0), V(2, 0) });
            Assert.IsTrue(fx.Removed.Contains(V(1, 1)));
            Assert.IsFalse(fx.Removed.Contains(V(0, 1)));
        }

        [Test] public void Ice_Cracks_Instead_Of_Removed_And_Portal_Is_Never_Removed()
        {
            var b = Row(1, 1, 1);
            b.Get(V(1, 0)).Obstacle = Obstacle.Ice; b.Get(V(1, 0)).ObstacleDurability = 2;
            var fx = PathConnectionModule.ResolveEffects(b, new[] { V(0, 0), V(1, 0), V(2, 0) });
            Assert.IsFalse(fx.Removed.Contains(V(1, 0)));
            CollectionAssert.AreEqual(new[] { V(1, 0) }, fx.IceCracked);

            var b2 = new PuzzleBoard(3, 1);
            b2.Set(V(0, 0), ArrowTileData.Arrow(1)); b2.Set(V(1, 0), ArrowTileData.Portal(1)); b2.Set(V(2, 0), ArrowTileData.Portal(1));
            var fx2 = PathConnectionModule.ResolveEffects(b2, new[] { V(0, 0), V(1, 0), V(2, 0) });
            Assert.AreEqual(1, fx2.Removed.Count);
        }

        [Test] public void Availability_Detects_Dead_Board_And_SoftRefresh_Runs_Once()
        {
            var b = new PuzzleBoard(3, 3);
            int[,] c = { { 0, 1, 0 }, { 1, 0, 1 }, { 0, 1, 0 } }; // checkerboard: no 3 same-colour connected
            for (int x = 0; x < 3; x++) for (int y = 0; y < 3; y++) b.Set(V(x, y), ArrowTileData.Arrow(c[x, y]));
            Assert.IsFalse(PathAvailabilityChecker.HasAnyValidPath(b));
            var outcome = PathAvailabilityChecker.CheckAndSoftRefresh(b, new Random(1));
            Assert.AreNotEqual(RefreshOutcome.HadMove, outcome);
            Assert.AreEqual(outcome == RefreshOutcome.RefreshedWithMove, PathAvailabilityChecker.HasAnyValidPath(b));
        }

        [Test] public void Availability_Agrees_With_Validator_On_Random_Boards()
        {
            var rng = new Random(42);
            for (int n = 0; n < 200; n++)
            {
                var b = new PuzzleBoard(4, 4);
                for (int x = 0; x < 4; x++) for (int y = 0; y < 4; y++) b.Set(V(x, y), ArrowTileData.Arrow(rng.Next(3)));
                bool brute = BruteForceHasPath(b);
                Assert.AreEqual(brute, PathAvailabilityChecker.HasAnyValidPath(b), "board " + n);
            }
        }

        private static bool BruteForceHasPath(PuzzleBoard b)
        {
            var cells = new List<Vec2I>();
            for (int x = 0; x < b.Width; x++) for (int y = 0; y < b.Height; y++) cells.Add(V(x, y));
            foreach (var a in cells) foreach (var c in cells) foreach (var d in cells)
                if (PathConnectionModule.ValidatePath(b, new[] { a, c, d }) == PathResult.Valid) return true;
            return false;
        }
    }
}
