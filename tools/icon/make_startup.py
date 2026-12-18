import asyncio
from playwright.async_api import async_playwright
SIZES=[(320,568,2),(375,667,2),(414,736,3),(375,812,3),(414,896,2),(414,896,3),(390,844,3),(428,926,3),(393,852,3),(430,932,3),(402,874,3),(440,956,3),(420,912,3)]
async def main():
    async with async_playwright() as p:
        b=await p.chromium.launch(executable_path="/opt/pw-browsers/chromium", args=["--no-sandbox"])
        for w,h,r in SIZES:
            ctx=await b.new_context(viewport={'width':w,'height':h},device_scale_factor=r)
            pg=await ctx.new_page()
            await pg.route('**/flutter_bootstrap.js', lambda rt: rt.abort())
            await pg.goto('http://localhost:8765/')
            await pg.add_style_tag(content='#splash img,#splash .dots span{animation:none!important}')
            await asyncio.sleep(0.4)
            await pg.screenshot(path=f'/home/user/study_routine_app/web/splash/launch-{w}x{h}@{r}x.png')
            await ctx.close()
        await b.close()
asyncio.run(main())
# 용량 줄이기(128색)
import glob
from PIL import Image
for f in glob.glob('/home/user/study_routine_app/web/splash/*.png'):
    Image.open(f).convert('RGB').quantize(colors=128, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.FLOYDSTEINBERG).save(f, optimize=True)
