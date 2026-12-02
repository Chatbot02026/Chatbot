/* Qrup yazışması üçün arxa fon effekti: düşən yaşıl 0/1 rəqəmləri ("matrix yağışı").
   .chatwrap elementinin içinə canvas qoyur. Yüngüldür: 30 kadr/san, yalnız görünəndə işləyir,
   «animasiyanı azalt» seçilibsə yalnız bir statik kadr çəkir. */
(function(){
  const still = matchMedia('(prefers-reduced-motion: reduce)').matches;
  const FONT = 16, STEP = 1000 / 30;

  function attach(wrap){
    if(wrap.querySelector(':scope > canvas.rain')) return;
    const cv = document.createElement('canvas');
    cv.className = 'rain';
    cv.setAttribute('aria-hidden', 'true');
    wrap.prepend(cv);
    const x = cv.getContext('2d');
    let W = 0, H = 0, drops = [], raf = 0, last = 0, visible = true;

    function size(){
      const r = wrap.getBoundingClientRect();
      W = cv.width = Math.max(1, Math.round(r.width));
      H = cv.height = Math.max(1, Math.round(r.height));
      const cols = Math.ceil(W / FONT);
      drops = Array.from({ length: cols }, (_, i) => drops[i] ?? Math.random() * -H / FONT);
      x.font = `${FONT}px "JetBrains Mono", monospace`;
    }

    function frame(t){
      raf = 0;
      if(!visible || document.hidden) return;
      if(t - last >= STEP){
        last = t;
        // əvvəlki kadrı yavaş-yavaş sil (iz effekti, canvas şəffaf qalır)
        x.globalCompositeOperation = 'destination-out';
        x.fillStyle = 'rgba(0,0,0,.12)';
        x.fillRect(0, 0, W, H);
        x.globalCompositeOperation = 'source-over';
        for(let i = 0; i < drops.length; i++){
          const y = drops[i] * FONT;
          if(y > 0){
            x.fillStyle = 'rgba(190,255,220,.95)';           // parlaq baş
            x.fillText(Math.random() < .5 ? '0' : '1', i * FONT, y);
            x.fillStyle = 'rgba(0,230,118,.55)';              // yaşıl iz
            x.fillText(Math.random() < .5 ? '0' : '1', i * FONT, y - FONT);
          }
          if(y > H && Math.random() > .975) drops[i] = 0;
          drops[i] += .5 + (i % 3) * .15;
        }
      }
      raf = requestAnimationFrame(frame);
    }
    const start = () => { if(!raf && !still) raf = requestAnimationFrame(frame); };

    size();
    if(still){
      // statik: səpələnmiş rəqəmlər
      x.fillStyle = 'rgba(0,230,118,.35)';
      for(let i = 0; i < W * H / 2600; i++) x.fillText(Math.random() < .5 ? '0' : '1', Math.random() * W, Math.random() * H);
      return;
    }
    new ResizeObserver(size).observe(wrap);
    new IntersectionObserver(e => { visible = e[0].isIntersecting; if(visible) start(); }).observe(wrap);
    document.addEventListener('visibilitychange', () => { if(!document.hidden) start(); });
    start();
  }

  function init(){ document.querySelectorAll('.chatwrap').forEach(attach); }
  window.ChatFX = { attach, init };
  if(document.readyState === 'loading') document.addEventListener('DOMContentLoaded', init); else init();
})();
