#pragma once

#include <cstdint>

// Which enemies Tab considers, and where a new run of presses starts. Checked by tests/tab-target/policy.cpp.
namespace TabTarget {

constexpr float TwoPi = 6.2831855f;

// Half the width of the area ahead, in radians: the game's own, and the wider one used when ordering by distance.
constexpr float OriginalHalfArc = 0.52359879f;  // 30 degrees
constexpr float DistanceHalfArc = 1.0471976f;   // 60 degrees

constexpr float AheadRangeSq = 41.0f * 41.0f;
constexpr float NearRangeSq = 10.0f * 10.0f;    // in any direction

// angle is the direction to the enemy relative to where the player faces, from 0 to TwoPi.
inline bool IsAhead(float angle, bool byDistance) {
    const float half = byDistance ? DistanceHalfArc : OriginalHalfArc;
    return angle < half || angle > TwoPi - half;
}

inline float MaxRangeSq(bool ahead) {
    return ahead ? AheadRangeSq : NearRangeSq;
}

// The game puts everything ahead before everything else. By distance there is one group.
inline int32_t SortGroup(bool ahead, bool byDistance) {
    return !byDistance && ahead ? 1 : 0;
}

// The first pick of a new list. By distance, the nearest enemy is passed over when it is already the target.
inline uint32_t FirstIndex(uint32_t count, bool nearestIsTarget, bool byDistance) {
    return byDistance && nearestIsTarget && count > 1 ? 1 : 0;
}

}  // namespace TabTarget
