using System;

namespace BloomArrows.Puzzle
{
    /// Refill rules: never spawns obstacles or portals. Weights are per-mille [추정, 플레이테스트로 조정].
    public sealed class TileSpawnConfig
    {
        public int ColorCount = 4;
        public int BombPermille = 0;
        public int RainbowPermille = 0;
        public int JumpPermille = 0;
        public int RotatePermille = 0;
        public int ColorChangePermille = 0;

        public ArrowTileData Spawn(Random rng)
        {
            if (ColorCount <= 0) throw new InvalidOperationException("ColorCount must be > 0");
            int r = rng.Next(1000);
            int acc = 0;
            if (r < (acc += BombPermille)) return ArrowTileData.Of(TileType.Bomb);
            if (r < (acc += RainbowPermille)) return ArrowTileData.Of(TileType.Rainbow);
            if (r < (acc += JumpPermille)) return ArrowTileData.Of(TileType.Jump);
            if (r < (acc += RotatePermille)) return ArrowTileData.Of(TileType.Rotate);
            if (r < (acc += ColorChangePermille)) return ArrowTileData.Of(TileType.ColorChange);
            return ArrowTileData.Arrow(rng.Next(ColorCount), (Direction)rng.Next(4));
        }
    }
}
