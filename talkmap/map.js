(() => {
  "use strict";
  const config = JSON.parse(document.getElementById("map-config").textContent);
  const requestedLanguage = new URLSearchParams(window.location.search).get("lang");
  const language = ["en", "de", "fr"].includes(requestedLanguage) ? requestedLanguage : "en";
  const ui = config.labels[language];
  const status = document.getElementById("map-status");
  const mapElement = document.getElementById("map");
  const buttons = [...document.querySelectorAll("[data-region]")];
  const prefix = (config.baseurl || "").replace(/\/$/, "");
  const languagePrefix = language === "en" ? "" : "/" + language;
  const listLink = document.getElementById("map-list-link");
  const reduceMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches;

  document.documentElement.lang = language;
  document.title = ui.map_title + " — Erik Haufs";
  mapElement.setAttribute("aria-label", ui.map_title);
  document.querySelector(".map-toolbar").setAttribute("aria-label", ui.map_regions);
  status.textContent = ui.map_unavailable;
  listLink.textContent = ui.map_locations;
  listLink.href = prefix + languagePrefix + "/talkmap.html#map-locations";
  const regionLabels = { all: ui.map_all, europe: ui.map_europe, america: ui.map_america };
  buttons.forEach(button => {
    button.textContent = regionLabels[button.dataset.region];
    button.disabled = true;
  });
  if (!window.L) return;
  status.textContent = ui.map_loading;

  function popupFor(location) {
    const container = document.createElement("section");
    const heading = document.createElement("h2");
    heading.textContent = location.city;
    container.append(heading);
    const list = document.createElement("ul");
    location.events.forEach(event => {
      const item = document.createElement("li");
      const title = document.createElement(event.url ? "a" : "span");
      title.textContent = event.venue;
      if (event.url) {
        title.href = prefix + event.url;
        title.target = "_parent";
      }
      item.append(title);
      const meta = document.createElement("span");
      meta.className = "map-event-meta";
      meta.textContent = [ui.types[event.type], event.year].filter(Boolean).join(" · ");
      item.append(meta);
      list.append(item);
    });
    container.append(list);
    return container;
  }

  fetch(new URL("locations.json", window.location.href))
    .then(response => {
      if (!response.ok) throw new Error("Map data unavailable");
      return response.json();
    })
    .then(data => {
      if (!data.locations.length) throw new Error("No locations available");
      const map = L.map(mapElement, {
        zoomControl: false, scrollWheelZoom: false,
        zoomAnimation: !reduceMotion, fadeAnimation: !reduceMotion,
        markerZoomAnimation: !reduceMotion
      });
      // Set a view before adding markers so their keyboard-focusable elements exist.
      map.fitBounds(data.locations.map(location => [location.latitude, location.longitude]), { padding: [35, 35], maxZoom: 7 });
      L.control.zoom({ zoomInTitle: ui.map_zoom_in, zoomOutTitle: ui.map_zoom_out }).addTo(map);
      mapElement.querySelector(".leaflet-control-zoom-in").setAttribute("aria-label", ui.map_zoom_in);
      mapElement.querySelector(".leaflet-control-zoom-out").setAttribute("aria-label", ui.map_zoom_out);
      let loadedTile = false;
      const tiles = L.tileLayer("https://tile.openstreetmap.org/{z}/{x}/{y}.png", {
        maxZoom: 19,
        attribution: '&copy; <a href="https://www.openstreetmap.org/copyright" target="_blank" rel="noopener">OpenStreetMap</a> contributors'
      });
      tiles.on("tileload", () => { loadedTile = true; status.hidden = true; });
      tiles.on("tileerror", () => {
        if (!loadedTile) {
          status.textContent = ui.map_tiles_unavailable;
          status.hidden = false;
        }
      });
      tiles.addTo(map);
      data.locations.forEach(location => {
        const marker = L.marker([location.latitude, location.longitude], {
          icon: L.divIcon({ className: "talk-marker", html: String(location.events.length), iconSize: [28, 28], iconAnchor: [14, 14] }),
          title: location.city, keyboard: true, riseOnHover: true
        }).addTo(map).bindPopup(popupFor(location), { maxWidth: 300, autoPan: true });
        marker.getElement().setAttribute("aria-label", location.city);
      });
      function showRegion(region) {
        const locations = data.locations.filter(location => region === "all" || (region === "europe" ? location.longitude >= -25 : location.longitude < -25));
        map.fitBounds(locations.map(location => [location.latitude, location.longitude]), { padding: [35, 35], maxZoom: 7, animate: false });
        buttons.forEach(button => button.setAttribute("aria-pressed", String(button.dataset.region === region)));
      }
      buttons.forEach(button => {
        button.disabled = false;
        button.addEventListener("click", () => showRegion(button.dataset.region));
      });
      showRegion("all");
      window.addEventListener("resize", () => map.invalidateSize());
    })
    .catch(error => {
      console.error('Unable to initialize the talk map:', error);
      status.textContent = ui.map_unavailable;
      status.hidden = false;
    });
})();
