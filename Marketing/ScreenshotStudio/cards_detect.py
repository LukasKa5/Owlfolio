"""Finds the app's cards in a capture: runs of rows whose middle differs from the screen's margin color, then each
run's left and right edges. Prints (x0, y0, x1, y1) boxes, so concepts cut cards exactly at their edges."""
import sys
from PIL import Image
import numpy as np

def boxes(path, min_h=60, probe=None):
    a = np.asarray(Image.open(path).convert('RGB')).astype(int)
    h, w, _ = a.shape
    bg = a[:, 8, :]                                  # the margin, row by row
    xs = probe or [w // 2 - 200, w // 2, w // 2 + 200]
    diff = np.zeros(h, bool)
    for x in xs:
        diff |= np.abs(a[:, x, :] - bg).sum(1) > 30
    out, start = [], None
    for y in range(h):
        if diff[y] and start is None: start = y
        if (not diff[y] or y == h - 1) and start is not None:
            if y - start >= min_h:
                mid = (start + y) // 2
                row = np.abs(a[mid] - bg[mid]).sum(1) > 30
                cols = np.where(row)[0]
                out.append((int(cols.min()), start, int(cols.max()) + 1, y))
            start = None
    return out

if __name__ == '__main__':
    for p in sys.argv[1:]:
        print(p.split('/')[-1], boxes(p))
