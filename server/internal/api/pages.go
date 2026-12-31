package api

import (
	"bytes"
	"embed"
	"html/template"
	"net/http"
)

//go:embed pages site
var pageFiles embed.FS

// pages are the website: what the stores and players need to read, by path.
// contact is the address on them.
func pages(contact string) map[string][]byte {
	out := map[string][]byte{}
	for path, files := range map[string][]string{"/{$}": {"home"}, "/destek": {"layout", "destek"}, "/gizlilik": {"layout", "gizlilik"}, "/sartlar": {"layout", "sartlar"}, "/hesap-silme": {"layout", "hesap-silme"}} {
		for i, f := range files {
			files[i] = "pages/" + f + ".html"
		}
		var b bytes.Buffer
		if err := template.Must(template.ParseFS(pageFiles, files...)).Execute(&b, contact); err != nil {
			panic(err) // at the start
		}
		out[path] = b.Bytes()
	}
	return out
}

func page(body []byte) http.HandlerFunc {
	return func(w http.ResponseWriter, _ *http.Request) {
		h := w.Header()
		h.Set("Content-Type", "text/html; charset=utf-8")
		h.Set("Content-Security-Policy", "default-src 'none'; img-src 'self'; font-src 'self'; script-src 'self'; style-src 'self' 'unsafe-inline'; base-uri 'none'; frame-ancestors 'none'")
		h.Set("X-Content-Type-Options", "nosniff")
		w.Write(body)
	}
}

// siteFile sends the front page's pictures, fonts and script.
func siteFile(w http.ResponseWriter, r *http.Request) {
	h := w.Header()
	h.Set("Cache-Control", "public, max-age=3600")
	h.Set("X-Content-Type-Options", "nosniff")
	http.ServeFileFS(w, r, pageFiles, "site/"+r.PathValue("file"))
}
