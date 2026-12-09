using System;
using System.Collections.Generic;

namespace BloomArrows.Puzzle
{
    public enum RefreshOutcome { HadMove, RefreshedWithMove, RefreshedNoMove }

    public static class PathAvailabilityChecker
    {
        /// Early-exit DFS bounded to MinPathLength; every candidate is judged by PathConnectionModule.ValidatePath.
        public static bool HasAnyValidPath(PuzzleBoard board)
        {
            var path = new List<Vec2I>(PathConnectionModule.MinPathLength);
            for (int x = 0; x < board.Width; x++)
                for (int y = 0; y < board.Height; y++)
                {
                    path.Clear();
                    path.Add(new Vec2I(x, y));
                    if (PathConnectionModule.ValidatePath(board, path, false) != PathResult.Valid) continue;
                    if (Extend(board, path)) return true;
                }
            return false;
        }

        private static bool Extend(PuzzleBoard board, List<Vec2I> path)
        {
            if (path.Count == PathConnectionModule.MinPathLength) return true;
            foreach (var n in PathConnectionModule.NextCandidates(board, path[path.Count - 1]))
            {
                path.Add(n);
                bool ok = PathConnectionModule.ValidatePath(board, path, false) == PathResult.Valid
                          && Extend(board, path);
                path.RemoveAt(path.Count - 1);
                if (ok) return true;
            }
            return false;
        }

        /// If no move exists, shuffle plain arrows ONCE (obstacle-free Arrow tiles only). Caller decides what to do if still stuck.
        public static RefreshOutcome CheckAndSoftRefresh(PuzzleBoard board, Random rng)
        {
            if (HasAnyValidPath(board)) return RefreshOutcome.HadMove;
            var cells = new List<Vec2I>();
            for (int x = 0; x < board.Width; x++)
                for (int y = 0; y < board.Height; y++)
                {
                    var p = new Vec2I(x, y);
                    var t = board.Get(p);
                    if (t.Type == TileType.Arrow && t.Obstacle == Obstacle.None) cells.Add(p);
                }
            var tiles = new List<ArrowTileData>();
            foreach (var p in cells) tiles.Add(board.Get(p));
            for (int i = tiles.Count - 1; i > 0; i--)
            {
                int j = rng.Next(i + 1);
                var tmp = tiles[i]; tiles[i] = tiles[j]; tiles[j] = tmp;
            }
            for (int i = 0; i < cells.Count; i++) board.Set(cells[i], tiles[i]);
            return HasAnyValidPath(board) ? RefreshOutcome.RefreshedWithMove : RefreshOutcome.RefreshedNoMove;
        }
    }
}
