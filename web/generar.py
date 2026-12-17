#!/usr/bin/env python3
"""Genera web/index.html (inglés) y web/es/index.html (español) desde una sola plantilla.
Uso: python3 web/generar.py   (los textos están en EN y ES, abajo; se cambian ahí, nunca en los .html)."""
from pathlib import Path

REPO = "https://github.com/monchilin81/squared-focus"
AQUI = Path(__file__).parent

# Iconos de trazo, 24x24, con el color del texto.
def icono(trazos, clase="ico"):
    return (f'<svg class="{clase}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" '
            f'stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">{trazos}</svg>')

MOVIL = icono('<rect x="7" y="2.5" width="10" height="19" rx="2.5"/><path d="M11 18.5h2"/>')
PORTATIL = icono('<rect x="4" y="5" width="16" height="11" rx="1.5"/><path d="M2 19h20"/>')
RELOJ = icono('<circle cx="12" cy="13.5" r="7.5"/><path d="M12 13.5V9.5M10 2.5h4M12 2.5v3.5"/>', "ico grande")
OCULTAR = icono('<rect x="4" y="4" width="16" height="16" rx="4.5"/><path d="M5.5 18.5l13-13"/>', "ico grande")
BARRAS = icono('<path d="M6 20v-7M12 20V5M18 20v-9"/>', "ico grande")
PAUSA = icono('<path d="M9 6v12M15 6v12"/>', "ico peq")
TAPA = icono('<rect x="4" y="5" width="16" height="11" rx="1.5"/><path d="M2 19h20M9 10.5h6"/>', "ico peq")
LUNA = icono('<path d="M20 14.5A8 8 0 1 1 9.5 4a6.5 6.5 0 0 0 10.5 10.5z"/>', "ico peq")
CSV = icono('<path d="M12 4v11M7.5 10.5 12 15l4.5-4.5M5 20h14"/>', "ico peq")
SI = '<span class="marca-si" aria-hidden="true">✓</span>'
NO = '<span class="marca-no" aria-hidden="true">✕</span>'

# La gráfica: y = x (recta gris, discontinua) e y = x² (curva azul), entre 0 y 3, en un lienzo de 600x320.
def grafica(t):
    px = lambda v: 50 + 510 * v / 3
    py = lambda v: 270 - 240 * v / 9
    curva = "M" + " L".join(f"{px(i / 20):.1f},{py((i / 20) ** 2):.1f}" for i in range(61))
    area = curva + f" L{px(3):.1f},270 L50,270 Z"
    return f'''<figure class="grafica">
  <svg viewBox="0 0 600 320" role="img" aria-labelledby="g-titulo g-desc">
    <title id="g-titulo">{t["g_titulo"]}</title>
    <desc id="g-desc">{t["g_desc"]}</desc>
    <path class="g-area" d="{area}"/>
    <path class="g-eje" d="M50 30V270H570"/>
    <path class="g-x" d="M{px(0)},{py(0)} L{px(3):.1f},{py(3):.1f}"/>
    <path class="g-x2" d="{curva}"/>
    <circle class="g-cruce" cx="{px(1):.1f}" cy="{py(1):.1f}" r="4"/>
    <text class="g-etq g-etq-x2" x="{px(3) - 8:.1f}" y="{py(9) + 4:.1f}" text-anchor="end">{t["g_x2"]}</text>
    <text class="g-etq g-etq-x" x="{px(3) - 8:.1f}" y="{py(3) - 12:.1f}" text-anchor="end">{t["g_x"]}</text>
    <text class="g-nota" x="{px(1) - 10:.1f}" y="{py(1) - 16:.1f}" text-anchor="end">{t["g_cruce"]}</text>
    <text class="g-eje-t" x="570" y="296" text-anchor="end">{t["g_eje_x"]}</text>
    <text class="g-eje-t" x="0" y="0" transform="translate(34 30) rotate(-90)" text-anchor="end">{t["g_eje_y"]}</text>
  </svg>
  <figcaption>{t["g_pie"]}</figcaption>
</figure>'''

def pagina(t, raiz):
    img = f"{raiz}img/"
    capturas = "\n".join(
        f'  <picture><source srcset="{img}{t["lang"]}-{n}-oscuro.png" media="(prefers-color-scheme: dark)">'
        f'<img src="{img}{t["lang"]}-{n}-claro.png" alt="{alt}" width="316" height="{h}"></picture>'
        for n, alt, h in [("3d-inicio-bloqueo", t["alt1"], 448), ("6-pausa", t["alt2"], 331), ("10-historial", t["alt3"], 438)])
    pasos = "\n".join(
        f'      <li><div class="paso-ico">{ico}</div><span class="num">{i}</span><h3>{titulo}</h3><p>{texto}</p></li>'
        for i, (ico, (titulo, texto)) in enumerate(zip([RELOJ, OCULTAR, BARRAS], t["pasos"]), 1))
    extras = "\n".join(f'      <li>{ico}{texto}</li>' for ico, texto in zip([PAUSA, TAPA, LUNA, CSV], t["extras"]))
    instalar = "\n".join(f"      <li>{p}</li>" for p in t["instalar"])
    estrella = f'<a class="boton" href="{REPO}">★ {t["estrella"]} <span class="cuenta" data-estrellas></span></a>'
    return f'''<!doctype html>
<html lang="{t["lang"]}">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>{t["titulo"]}</title>
  <meta name="description" content="{t["descripcion"]}">
  <link rel="icon" href="{img}favicon.png">
  <link rel="alternate" hreflang="en" href="{raiz if t["lang"] == "es" else "./"}">
  <link rel="alternate" hreflang="es" href="{"./" if t["lang"] == "es" else "es/"}">
  <link rel="stylesheet" href="{raiz}estilo.css">
  <meta property="og:title" content="Squared Focus">
  <meta property="og:description" content="{t["og"]}">
  <meta property="og:image" content="{img}icon-256.png">
</head>
<body>
<div class="envoltura">
  <header>
    <a class="marca" href="./"><img src="{img}icon.png" alt="">Squared Focus</a>
    <nav>
      <a href="{t["otro_href"]}" lang="{t["otro_lang"]}" hreflang="{t["otro_lang"]}">{t["otro"]}</a>
      <a href="{REPO}">GitHub</a>
    </nav>
  </header>

  <main>
    <div class="portada">
      <img class="icono" src="{img}icon.png" alt="{t["alt_icono"]}">
      <h1>{t["h1"]}</h1>
      <p class="entrada">{t["entrada"]}</p>
      <div class="botones">
        <a class="boton principal" href="{REPO}/releases/latest">{t["descargar"]}</a>
        {estrella}
      </div>
      <p class="nota">{t["nota"]}</p>
    </div>
  </main>
</div>

<div class="capturas" aria-label="{t["capturas"]}">
{capturas}
</div>

<div class="envoltura">
  <section>
    <h2>{t["h_por_que"]}</h2>
    <div class="comparar">
      <div class="tarjeta"><div class="t-cab">{MOVIL}<span>{t["c1_t"]}</span>{SI}</div><p>{t["c1"]}</p></div>
      <div class="tarjeta"><div class="t-cab">{PORTATIL}<span>{t["c2_t"]}</span>{NO}</div><p>{t["c2"]}</p></div>
      <div class="tarjeta destacada"><div class="t-cab"><img src="{img}icon.png" alt="" class="ico"><span>Squared Focus</span>{SI}</div><p>{t["c3"]}</p></div>
    </div>
  </section>

  <section>
    <h2>{t["h_que"]}</h2>
    <ol class="pasos-visuales">
{pasos}
    </ol>
    <ul class="extras">
{extras}
    </ul>
  </section>

  <section>
    <h2>{t["h_cuadrado"]}</h2>
{grafica(t)}
    <p>{t["cuadrado"]}</p>
  </section>

  <section>
    <h2>{t["h_privada"]}</h2>
    <p>{t["privada"]}</p>
  </section>

  <section>
    <h2>{t["h_instalar"]}</h2>
    <ol class="pasos">
{instalar}
    </ol>
  </section>

  <section>
    <h2>{t["h_open"]}</h2>
    <p>{t["open"]}</p>
    <div class="botones">{estrella}</div>
  </section>
</div>

<footer>
  <div class="envoltura">{t["pie"]}</div>
</footer>
<script src="{raiz}estrellas.js" defer></script>
</body>
</html>
'''

EN = dict(
    lang="en", otro="Español", otro_href="es/", otro_lang="es",
    titulo="Squared Focus: a free focus timer that blocks distracting apps on your Mac",
    descripcion="Free, open-source menu bar focus timer for macOS. Pick a subject, start the clock, and distracting apps stay blocked until you're done. Everything stays on your Mac.",
    og="Free, open-source focus timer for the Mac that blocks distracting apps.",
    alt_icono="Squared Focus icon", h1="Focus, squared.",
    entrada="A free, open-source focus timer for your Mac's menu bar. Pick a subject, start the clock, and the apps that pull you away stay blocked until you're done.",
    descargar="Download for macOS", estrella="Star on GitHub", nota="macOS 15 or later · Free · MIT license",
    capturas="Screenshots", alt1="Pick a subject, a timer and the apps to block",
    alt2="A break: apps are free for up to 5 minutes", alt3="History by day, week and subject",
    h_por_que="Why it exists",
    c1_t="On your iPhone", c1="Plenty of focus apps. Pick what you're working on, start a timer, and the phone stays out of the way.",
    c2_t="On your Mac", c2="The options are paid, or they only block websites. WhatsApp, Telegram and Mail stay one click away.",
    c3="Free. Blocks apps, not just websites. No setup, no account, and everything stays on your Mac.",
    h_que="What it does",
    pasos=[("Pick a subject and a time", "Timer or stopwatch, straight from the menu bar."),
           ("Focus", "The apps you chose disappear and notifications go quiet. Try to open one and the screen tells you to get back to work."),
           ("See what you did", "Today, this week and per subject. Under 10 minutes doesn't count as done.")],
    extras=["5-minute breaks, apps unlocked", "Close the lid and it pauses", "Do Not Disturb turns on by itself", "Export to CSV"],
    h_cuadrado='Why "squared"',
    g_titulo="x squared against x", g_desc="A straight line y = x and the curve y = x squared, from 0 to 3. They cross at 1, and after that the curve pulls far ahead.",
    g_x2="x² · without interruptions", g_x="x · with interruptions", g_cruce="the first minutes",
    g_eje_x="time focused →", g_eje_y="what you get done →",
    g_pie="An idea, not a measurement: the graph of y = x and y = x².",
    cuadrado="At first it barely shows. Keep going without interruptions and it takes off, while time full of interruptions only adds up in a straight line. Squared Focus takes the interruptions out so your focus can compound.",
    h_privada="Private by design",
    privada="Everything stays on your Mac. No account, no analytics, no servers. Your history is a file you can open, export or delete from Settings.",
    h_instalar="Install",
    instalar=["Download the app and drag it to Applications.",
              "It's not from the App Store, so the first time macOS asks you to confirm. Open System Settings → Privacy &amp; Security and click \"Open Anyway\".",
              "When the app asks, add the Silence shortcut. That's what turns Do Not Disturb on and off."],
    h_open="Free and open source",
    open="Squared Focus is free and MIT licensed. If it helps you, a star on GitHub helps other students find it.",
    pie='Made by <a href="https://www.damianvidalc.com">Damián Vidal</a>, a biomedical engineering student who studies with it every day.',
)

ES = dict(
    lang="es", otro="English", otro_href="../", otro_lang="en",
    titulo="Squared Focus: temporizador de concentración gratis que bloquea apps en tu Mac",
    descripcion="Temporizador de concentración gratis y open source para la barra de menús del Mac. Eliges asignatura, empiezas y las apps que te distraen quedan bloqueadas hasta que acabas. Todo se queda en tu Mac.",
    og="Temporizador de concentración gratis y open source para el Mac que bloquea las apps que distraen.",
    alt_icono="Icono de Squared Focus", h1="Concentración al cuadrado.",
    entrada="Un temporizador de concentración gratis y open source para la barra de menús del Mac. Eliges asignatura, empiezas, y las apps que te distraen quedan bloqueadas hasta que acabas.",
    descargar="Descargar para macOS", estrella="Dale una estrella", nota="macOS 15 o posterior · Gratis · Licencia MIT",
    capturas="Capturas", alt1="Eliges asignatura, tiempo y las apps que se bloquean",
    alt2="Pausa: las apps quedan libres hasta 5 minutos", alt3="Historial por día, semana y asignatura",
    h_por_que="Por qué existe",
    c1_t="En el iPhone", c1="Hay muchas apps de concentración. Eliges en qué estás, pones el temporizador y el móvil deja de molestar.",
    c2_t="En el Mac", c2="Las opciones son de pago o solo bloquean webs. WhatsApp, Telegram y Mail siguen a un clic.",
    c3="Gratis. Bloquea apps, no solo webs. Sin configurar nada, sin cuenta, y todo se queda en tu Mac.",
    h_que="Qué hace",
    pasos=[("Eliges asignatura y tiempo", "Temporizador o cronómetro, desde la barra de menús."),
           ("Te concentras", "Las apps que elegiste desaparecen y las notificaciones se callan. Si intentas abrir una, la pantalla te dice que vuelvas a lo tuyo."),
           ("Ves lo que has hecho", "Hoy, esta semana y por asignatura. Menos de 10 minutos no cuenta como completada.")],
    extras=["Pausas de 5 minutos, con las apps libres", "Si cierras la tapa, se pausa", "No molestar se pone solo", "Exportar a CSV"],
    h_cuadrado="Por qué «al cuadrado»",
    g_titulo="x al cuadrado frente a x", g_desc="Una recta y = x y la curva y = x al cuadrado, de 0 a 3. Se cruzan en 1 y a partir de ahí la curva se dispara.",
    g_x2="x² · sin interrupciones", g_x="x · con interrupciones", g_cruce="los primeros minutos",
    g_eje_x="tiempo concentrado →", g_eje_y="lo que avanzas →",
    g_pie="Una idea, no una medida: la gráfica de y = x y de y = x².",
    cuadrado="Al principio apenas se nota. Si sigues sin interrupciones, se dispara, mientras que el tiempo lleno de interrupciones solo suma en línea recta. Squared Focus quita las interrupciones para que tu concentración rinda al cuadrado.",
    h_privada="Privada de verdad",
    privada="Todo se queda en tu Mac. Sin cuenta, sin analítica y sin servidores. Tu historial es un archivo que puedes abrir, exportar o borrar desde Ajustes.",
    h_instalar="Instalarla",
    instalar=["Descarga la app y arrástrala a Aplicaciones.",
              "Como no viene del App Store, la primera vez macOS te pide confirmarlo. Abre Ajustes del Sistema → Privacidad y seguridad y pulsa «Abrir igualmente».",
              "Cuando la app te lo pida, añade el atajo del silencio. Es lo que pone y quita No molestar."],
    h_open="Gratis y open source",
    open="Squared Focus es gratis y tiene licencia MIT. Si te sirve, una estrella en GitHub ayuda a que la encuentren otros estudiantes.",
    pie='Hecha por <a href="https://www.damianvidalc.com">Damián Vidal</a>, estudiante de Ingeniería Biomédica que estudia con ella cada día.',
)

(AQUI / "index.html").write_text(pagina(EN, ""), encoding="utf-8")
(AQUI / "es").mkdir(exist_ok=True)
(AQUI / "es" / "index.html").write_text(pagina(ES, "../"), encoding="utf-8")
print("ok: index.html y es/index.html")
