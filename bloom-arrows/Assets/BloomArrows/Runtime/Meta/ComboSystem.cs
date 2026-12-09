using System;

namespace BloomArrows.Meta
{
    public enum BloomTier { None = 0, Bloom, FullBloom }

    /// Combo grows with paths of at least ComboMinLength; a minimal path resets it. Rejected paths never touch it.
    public sealed class ComboSystem
    {
        public const int ComboMinLength = 4;
        public const int BloomLength = 5;
        public const int FullBloomLength = 8;
        public const int MaxStepsForMultiplier = 10;

        public int Combo { get; private set; }

        public static BloomTier TierFor(int pathLength) =>
            pathLength >= FullBloomLength ? BloomTier.FullBloom : pathLength >= BloomLength ? BloomTier.Bloom : BloomTier.None;

        /// 1.0 at combo 0, +0.1 per step, capped at 2.0 [추정].
        public static double MultiplierFor(int combo) => 1.0 + 0.1 * Math.Min(Math.Max(combo, 0), MaxStepsForMultiplier);

        /// Returns the multiplier to apply to THIS path (after counting it).
        public double RegisterSuccess(int pathLength)
        {
            if (pathLength >= ComboMinLength) Combo++; else Combo = 0;
            return MultiplierFor(Combo);
        }

        public void Reset() => Combo = 0;
    }
}
