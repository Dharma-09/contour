# Demo video

The demo videos in `docs/` are drawn in code. Every frame is a pure function of time, so a render is repeatable.

```sh
npm install playwright          # once; needs Chromium and ffmpeg
node render.js contour 1920 1080 ../docs/contour-demo.mp4            # landscape, for GitHub and X
node render.js contour 1080 1920 ../docs/contour-demo-vertical.mp4   # vertical, for Reels, TikTok and Shorts
node render.js contour 1920 1080 --stills 2,5,10                # preview frames as PNGs
```

Edit the timings and text in `contour.js`. Shared drawing helpers are in `lib.js`.
