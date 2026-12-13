int aimHitScore(int dstIndex) => dstIndex + 4;
int aimMissPenalty(int dstIndex) => (6 - dstIndex).clamp(0, 6);
