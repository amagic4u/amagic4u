using System;
using System.Collections.Generic;

namespace BloomArrows.Puzzle
{
    public enum PathResult
    {
        Valid, Empty, TooShort, OutOfBounds, EmptyTile, Revisit, NotConnected, ColorMismatch, ThornBlocked
    }

    public sealed class EffectResult
    {
        public readonly HashSet<Vec2I> Removed = new HashSet<Vec2I>();
        public readonly List<Vec2I> IceCracked = new List<Vec2I>();
        public readonly List<Vec2I> RotateTargets = new List<Vec2I>();
        public readonly List<Vec2I> ColorChangeTargets = new List<Vec2I>();
        public bool Truncated;
    }

    /// <summary>Pure rules for path validation and effect resolution (no Unity dependency).</summary>
    public static class PathConnectionModule
    {
        public const int MinPathLength = 3;
        private static readonly Vec2I[] Dirs4 = { new Vec2I(0, -1), new Vec2I(1, 0), new Vec2I(0, 1), new Vec2I(-1, 0) };

        /// Arrow tiles constrain colour, Rainbow is a wildcard, every other special tile is a colourless connector.
        public static int ResolvePathColor(PuzzleBoard board, IReadOnlyList<Vec2I> path)
        {
            for (int i = 0; i < path.Count; i++)
            {
                if (!board.InBounds(path[i])) continue;
                var t = board.Get(path[i]);
                if (t.Type == TileType.Arrow) return t.ColorId;
            }
            return -1;
        }

        /// Neighbouring cells reachable in ONE step from cur (rules shared by validator and availability checker).
        public static IEnumerable<Vec2I> NextCandidates(PuzzleBoard board, Vec2I cur)
        {
            var t = board.Get(cur);
            foreach (var d in Dirs4)
            {
                var n = new Vec2I(cur.X + d.X, cur.Y + d.Y);
                if (board.InBounds(n)) yield return n;
                if (t.Type == TileType.Jump)
                {
                    var j = new Vec2I(cur.X + d.X * 2, cur.Y + d.Y * 2);
                    if (board.InBounds(j)) yield return j;
                }
            }
            if (t.Type == TileType.Portal)
            {
                var partner = board.FindPortalPartner(cur);
                if (partner.HasValue) yield return partner.Value;
            }
        }

        public static bool IsStepAllowed(PuzzleBoard board, Vec2I from, Vec2I to)
        {
            foreach (var c in NextCandidates(board, from)) if (c == to) return true;
            return false;
        }

        public static PathResult ValidatePath(PuzzleBoard board, IReadOnlyList<Vec2I> path, bool requireMinLength = true)
        {
            if (board == null) throw new ArgumentNullException(nameof(board));
            if (path == null || path.Count == 0) return PathResult.Empty;

            var seen = new HashSet<Vec2I>();
            int color = -1;
            for (int i = 0; i < path.Count; i++)
            {
                var p = path[i];
                if (!board.InBounds(p)) return PathResult.OutOfBounds;
                var t = board.Get(p);
                if (t.Type == TileType.Empty) return PathResult.EmptyTile;
                if (t.Obstacle == Obstacle.Thorn) return PathResult.ThornBlocked;
                if (!seen.Add(p)) return PathResult.Revisit;
                if (i > 0 && !IsStepAllowed(board, path[i - 1], p)) return PathResult.NotConnected;
                if (t.Type == TileType.Arrow)
                {
                    if (color == -1) color = t.ColorId;
                    else if (color != t.ColorId) return PathResult.ColorMismatch;
                }
            }
            if (requireMinLength && path.Count < MinPathLength) return PathResult.TooShort;
            return PathResult.Valid;
        }

        private static bool Removable(ArrowTileData t) => t.Type != TileType.Empty && t.Type != TileType.Portal;

        /// Queue BFS, hard cap W*H*4 iterations. Does NOT mutate the board.
        public static EffectResult ResolveEffects(PuzzleBoard board, IReadOnlyList<Vec2I> path)
        {
            var res = new EffectResult();
            int pathColor = ResolvePathColor(board, path);
            var queue = new Queue<Vec2I>();
            var processed = new HashSet<Vec2I>();
            var iceSeen = new HashSet<Vec2I>();
            int cap = board.Width * board.Height * 4;
            int iter = 0;

            void Mark(Vec2I p)
            {
                var t = board.Get(p);
                if (!Removable(t)) return;
                if (t.Obstacle == Obstacle.Ice && t.ObstacleDurability > 0)
                {
                    if (iceSeen.Add(p)) res.IceCracked.Add(p);
                    return;
                }
                res.Removed.Add(p);
            }

            foreach (var p in path) queue.Enqueue(p);

            while (queue.Count > 0)
            {
                if (++iter > cap) { res.Truncated = true; break; }
                var c = queue.Dequeue();
                if (!processed.Add(c)) continue;
                var t = board.Get(c);
                Mark(c);
                switch (t.Type)
                {
                    case TileType.Bomb:
                        for (int dx = -1; dx <= 1; dx++)
                            for (int dy = -1; dy <= 1; dy++)
                            {
                                var q = new Vec2I(c.X + dx, c.Y + dy);
                                if (!board.InBounds(q) || q == c) continue;
                                Mark(q);
                                if (!processed.Contains(q)) queue.Enqueue(q);
                            }
                        break;
                    case TileType.Rainbow:
                        if (pathColor >= 0)
                            for (int x = 0; x < board.Width; x++)
                                for (int y = 0; y < board.Height; y++)
                                {
                                    var q = new Vec2I(x, y);
                                    var o = board.Get(q);
                                    if (o.Type == TileType.Arrow && o.ColorId == pathColor)
                                    {
                                        Mark(q);
                                        if (!processed.Contains(q)) queue.Enqueue(q);
                                    }
                                }
                        break;
                    case TileType.Rotate:
                    case TileType.ColorChange:
                        foreach (var d in Dirs4)
                        {
                            var q = new Vec2I(c.X + d.X, c.Y + d.Y);
                            if (!board.InBounds(q) || board.Get(q).Type != TileType.Arrow) continue;
                            (t.Type == TileType.Rotate ? res.RotateTargets : res.ColorChangeTargets).Add(q);
                        }
                        break;
                }
            }
            // Targets that were destroyed by this move are no longer targets.
            res.RotateTargets.RemoveAll(q => res.Removed.Contains(q));
            res.ColorChangeTargets.RemoveAll(q => res.Removed.Contains(q));
            return res;
        }
    }
}
