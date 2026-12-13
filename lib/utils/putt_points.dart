int hitPoints(int dstIndex) {
  if (dstIndex <= 1) return 0;
  return dstIndex - 1;
}

int missPenalty(int dstIndex) {
  switch (dstIndex) {
    case 1:
      return -4;
    case 2:
      return -3;
    case 3:
      return -2;
    case 4:
      return -1;
    default:
      return 0;
  }
}
