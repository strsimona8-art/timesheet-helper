package httpserver

import (
 "context"
 "database/sql"
 "encoding/json"
 "net/http"
 "time"

 "timesheet/internal/database"
)

type response struct{ Data any `json:"data"` }
type apiError struct { Code string `json:"code"`; Message string `json:"message"` }

func writeJSON(w http.ResponseWriter,status int,value any){
 w.Header().Set("Content-Type","application/json; charset=utf-8")
 w.WriteHeader(status)
 _=json.NewEncoder(w).Encode(value)
}
func fail(w http.ResponseWriter,status int,code,message string){
 writeJSON(w,status,struct{Error apiError `json:"error"`}{apiError{code,message}})
}
func Handler(db *sql.DB,addr,version string) http.Handler {
 origin:="http://"+addr
 return http.HandlerFunc(func(w http.ResponseWriter,r *http.Request){
  w.Header().Set("Cache-Control","no-store")
  w.Header().Set("X-Content-Type-Options","nosniff")
  w.Header().Set("Referrer-Policy","no-referrer")
  w.Header().Set("Cross-Origin-Resource-Policy","same-origin")
  w.Header().Set("X-Frame-Options","DENY")
  // Restrict the local API to its configured origin; prevents DNS rebinding.
  if r.Host!=addr {fail(w,http.StatusForbidden,"host_rejected","Host is not allowed");return}
  if o:=r.Header.Get("Origin");o!=""&&o!=origin {fail(w,http.StatusForbidden,"origin_rejected","Origin is not allowed");return}
  if r.Header.Get("Sec-Fetch-Site")=="cross-site" {fail(w,http.StatusForbidden,"cross_site","Cross-site request denied");return}
  // Stage 0 intentionally has no mutating API at all.
  if r.Method!=http.MethodGet{
   w.Header().Set("Allow","GET")
   fail(w,http.StatusMethodNotAllowed,"method_not_allowed","Only GET is available");return
  }
  switch r.URL.Path {
  case "/api/v1/health":
   writeJSON(w,http.StatusOK,response{map[string]string{"status":"ok"}})
  case "/api/v1/ready":
   ctx,cancel:=context.WithTimeout(r.Context(),2*time.Second);defer cancel()
   if db==nil||db.PingContext(ctx)!=nil||database.CheckApplication(ctx,db)!=nil{
    fail(w,http.StatusServiceUnavailable,"not_ready","Database unavailable");return
   }
   writeJSON(w,http.StatusOK,response{map[string]string{"status":"ready"}})
  case "/api/v1/version":
   writeJSON(w,http.StatusOK,response{map[string]string{"version":version}})
  default:
   fail(w,http.StatusNotFound,"not_found","Endpoint not found")
  }
 })
}
func New(db *sql.DB,addr,version string)*http.Server{
 return &http.Server{
  Addr:addr,Handler:Handler(db,addr,version),
  ReadHeaderTimeout:5*time.Second,ReadTimeout:15*time.Second,
  WriteTimeout:15*time.Second,IdleTimeout:60*time.Second,MaxHeaderBytes:16384,
 }
}
