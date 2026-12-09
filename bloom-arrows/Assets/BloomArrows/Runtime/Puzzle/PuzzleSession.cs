using System;
using System.Collections.Generic;
using BloomArrows.Meta;

namespace BloomArrows.Puzzle
{
    public enum ObjectiveType { CollectColor, Score }
    public enum SessionState { InProgress, Cleared, Failed }

    public sealed class Objective
    {
        public ObjectiveType Type;
        public int TargetColorId;
        public int TargetCount;
    }

    public sealed class MoveResult
    {
        public bool Applied;                 // false => soft fail: no move consumed, combo untouched
        public PathResult Validation;
        public int RemovedCount;
        public int ScoreGained;
        public int Combo;
        public BloomTier Tier;
        public int IceCracked;
        public bool SoftRefreshed;
        public SessionState State;
    }

    /// Pure game-rule session: board + objective + moves + combo. The Unity layer only renders it.
    public sealed class PuzzleSession
    {
        public const int ScorePerTile = 10;

        public PuzzleBoard Board { get; }
        public Objective Objective { get; }
        public int MovesLeft { get; private set; }
        public int Score { get; private set; }
        public int Collected { get; private set; }
        public SessionState State { get; private set; } = SessionState.InProgress;
        public ComboSystem Combo { get; } = new ComboSystem();

        private readonly TileSpawnConfig _spawn;
        private readonly Random _rng;

        public event Action<MoveResult> OnMoveResolved;

        public PuzzleSession(PuzzleBoard board, Objective objective, int moves, TileSpawnConfig spawn, Random rng)
        {
            Board = board ?? throw new ArgumentNullException(nameof(board));
            Objective = objective ?? throw new ArgumentNullException(nameof(objective));
            if (moves <= 0) throw new ArgumentOutOfRangeException(nameof(moves));
            MovesLeft = moves;
            _spawn = spawn ?? throw new ArgumentNullException(nameof(spawn));
            _rng = rng ?? throw new ArgumentNullException(nameof(rng));
        }

        public MoveResult TryApplyPath(IReadOnlyList<Vec2I> path)
        {
            var result = new MoveResult { State = State, Combo = Combo.Combo };
            if (State != SessionState.InProgress) { result.Validation = PathResult.Empty; return Emit(result); }

            result.Validation = PathConnectionModule.ValidatePath(Board, path);
            if (result.Validation != PathResult.Valid) return Emit(result); // soft fail: nothing changes

            var fx = PathConnectionModule.ResolveEffects(Board, path);
            int pathColor = PathConnectionModule.ResolvePathColor(Board, path);

            int collectedNow = 0;
            foreach (var p in fx.Removed)
            {
                var t = Board.Get(p);
                if (t.Type == TileType.Arrow && Objective.Type == ObjectiveType.CollectColor && t.ColorId == Objective.TargetColorId)
                    collectedNow++;
            }
            foreach (var p in fx.IceCracked) Board.Get(p).ObstacleDurability--;
            foreach (var p in fx.IceCracked)
            {
                var t = Board.Get(p);
                if (t.ObstacleDurability <= 0) { t.Obstacle = Obstacle.None; t.ObstacleDurability = 0; }
            }
            foreach (var p in fx.RotateTargets) { var t = Board.Get(p); t.Dir = (Direction)(((int)t.Dir + 1) % 4); }
            foreach (var p in fx.ColorChangeTargets) { var t = Board.Get(p); t.ColorId = (t.ColorId + 1) % _spawn.ColorCount; }
            foreach (var p in fx.Removed) Board.Set(p, _spawn.Spawn(_rng)); // in-place refill, never obstacles/portals

            double mult = Combo.RegisterSuccess(path.Count);
            int gained = (int)Math.Round(fx.Removed.Count * ScorePerTile * mult);
            Score += gained;
            Collected += collectedNow;
            MovesLeft--;

            result.Applied = true;
            result.RemovedCount = fx.Removed.Count;
            result.ScoreGained = gained;
            result.Combo = Combo.Combo;
            result.Tier = ComboSystem.TierFor(path.Count);
            result.IceCracked = fx.IceCracked.Count;

            bool objectiveMet = Objective.Type == ObjectiveType.CollectColor
                ? Collected >= Objective.TargetCount : Score >= Objective.TargetCount;
            if (objectiveMet) State = SessionState.Cleared;
            else if (MovesLeft <= 0) State = SessionState.Failed;
            else
            {
                var outcome = PathAvailabilityChecker.CheckAndSoftRefresh(Board, _rng);
                result.SoftRefreshed = outcome != RefreshOutcome.HadMove;
                if (outcome == RefreshOutcome.RefreshedNoMove) State = SessionState.Failed; // deadlock after the single refresh
            }
            result.State = State;
            return Emit(result);
        }

        /// Rewarded-ad revive: only valid after a Failed state caused by running out of moves.
        public bool TryRevive(int extraMoves)
        {
            if (State != SessionState.Failed || extraMoves <= 0 || MovesLeft > 0) return false;
            MovesLeft = extraMoves;
            State = SessionState.InProgress;
            return true;
        }

        private MoveResult Emit(MoveResult r) { OnMoveResolved?.Invoke(r); return r; }
    }
}
