using System;

namespace BloomArrows.Puzzle
{
    public enum TileType { Arrow = 0, Bomb, Rainbow, Rotate, Jump, ColorChange, Portal, Empty }
    public enum Direction { Up = 0, Right, Down, Left }
    public enum Obstacle { None = 0, Ice, Thorn }

    public readonly struct Vec2I : IEquatable<Vec2I>
    {
        public readonly int X;
        public readonly int Y;
        public Vec2I(int x, int y) { X = x; Y = y; }
        public bool Equals(Vec2I o) => X == o.X && Y == o.Y;
        public override bool Equals(object obj) => obj is Vec2I o && Equals(o);
        public override int GetHashCode() => unchecked(X * 397) ^ Y;
        public static bool operator ==(Vec2I a, Vec2I b) => a.Equals(b);
        public static bool operator !=(Vec2I a, Vec2I b) => !a.Equals(b);
        public override string ToString() => "(" + X + "," + Y + ")";
        public static int Manhattan(Vec2I a, Vec2I b) => Math.Abs(a.X - b.X) + Math.Abs(a.Y - b.Y);
    }

    public sealed class ArrowTileData
    {
        public TileType Type;
        public int ColorId;
        public Direction Dir;
        public Obstacle Obstacle;
        public int ObstacleDurability;
        public int PortalPairId;

        public static ArrowTileData Arrow(int colorId, Direction dir = Direction.Up) =>
            new ArrowTileData { Type = TileType.Arrow, ColorId = colorId, Dir = dir };
        public static ArrowTileData Of(TileType type) => new ArrowTileData { Type = type };
        public static ArrowTileData Portal(int pairId) =>
            new ArrowTileData { Type = TileType.Portal, PortalPairId = pairId };

        public ArrowTileData Clone() => (ArrowTileData)MemberwiseClone();
    }

    public sealed class PuzzleBoard
    {
        public readonly int Width;
        public readonly int Height;
        private readonly ArrowTileData[,] _cells;

        public PuzzleBoard(int width, int height)
        {
            if (width <= 0 || height <= 0) throw new ArgumentOutOfRangeException(nameof(width), "Width/Height must be > 0");
            Width = width; Height = height;
            _cells = new ArrowTileData[width, height];
            for (int x = 0; x < width; x++)
                for (int y = 0; y < height; y++)
                    _cells[x, y] = ArrowTileData.Of(TileType.Empty);
        }

        public bool InBounds(Vec2I p) => p.X >= 0 && p.Y >= 0 && p.X < Width && p.Y < Height;

        public ArrowTileData Get(Vec2I p)
        {
            if (!InBounds(p)) throw new ArgumentOutOfRangeException(nameof(p), p.ToString());
            return _cells[p.X, p.Y];
        }

        public void Set(Vec2I p, ArrowTileData tile)
        {
            if (!InBounds(p)) throw new ArgumentOutOfRangeException(nameof(p), p.ToString());
            _cells[p.X, p.Y] = tile ?? throw new ArgumentNullException(nameof(tile));
        }

        /// <summary>Same PairId portal on the opposite side, or null.</summary>
        public Vec2I? FindPortalPartner(Vec2I p)
        {
            var t = Get(p);
            if (t.Type != TileType.Portal) return null;
            for (int x = 0; x < Width; x++)
                for (int y = 0; y < Height; y++)
                {
                    var q = new Vec2I(x, y);
                    if (q == p) continue;
                    var o = _cells[x, y];
                    if (o.Type == TileType.Portal && o.PortalPairId == t.PortalPairId) return q;
                }
            return null;
        }
    }
}
