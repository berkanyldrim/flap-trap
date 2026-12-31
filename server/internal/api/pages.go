package api

import (
	"bytes"
	"embed"
	"html/template"
	"net/http"
)

//go:embed pages
var pageFiles embed.FS

// pages are the website: what the stores and players need to read, by path.
// contact is the address on them.
func pages(contact string) map[string][]byte {
	out := map[string][]byte{}
	for path, file := range map[string]string{"/{$}": "home", "/destek": "destek", "/gizlilik": "gizlilik", "/sartlar": "sartlar", "/hesap-silme": "hesap-silme"} {
		var b bytes.Buffer
		if err := template.Must(template.ParseFS(pageFiles, "pages/layout.html", "pages/"+file+".html")).Execute(&b, contact); err != nil {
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
		h.Set("Content-Security-Policy", "default-src 'none'; style-src 'unsafe-inline'; base-uri 'none'; frame-ancestors 'none'")
		h.Set("X-Content-Type-Options", "nosniff")
		w.Write(body)
	}
}
