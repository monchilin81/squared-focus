// Enseña el número de estrellas del repositorio. Es la única conexión de la página, la hace el navegador de quien la visita.
// Si GitHub no contesta (o el repositorio aún es privado), el botón se queda sin número.
const REPO = "monchilin81/squared-focus";
fetch(`https://api.github.com/repos/${REPO}`, { headers: { Accept: "application/vnd.github+json" } })
  .then((r) => (r.ok ? r.json() : null))
  .then((d) => {
    if (!d || typeof d.stargazers_count !== "number") return;
    const n = new Intl.NumberFormat(document.documentElement.lang).format(d.stargazers_count);
    document.querySelectorAll("[data-estrellas]").forEach((el) => (el.textContent = n));
  })
  .catch(() => {});
