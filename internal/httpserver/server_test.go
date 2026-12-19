package httpserver

import(
 "net/http"
 "net/http/httptest"
 "testing"
)
func TestEndpoints(t *testing.T){
 const addr="127.0.0.1:8080"
 handler:=Handler(nil,addr,"test")
 cases:=[]struct{method,path,host,origin string;status int}{
  {"GET","/api/v1/health",addr,"",200},
  {"GET","/api/v1/version",addr,"",200},
  {"GET","/api/v1/ready",addr,"",503},
  {"GET","/other",addr,"",404},
  {"POST","/api/v1/health",addr,"",405},
  {"GET","/api/v1/health","evil.example","",403},
  {"GET","/api/v1/health",addr,"https://evil.example",403},
 }
 for _,c:=range cases{
  req:=httptest.NewRequest(c.method,"http://"+addr+c.path,nil)
  req.Host=c.host;if c.origin!=""{req.Header.Set("Origin",c.origin)}
  rr:=httptest.NewRecorder();handler.ServeHTTP(rr,req)
  if rr.Code!=c.status{t.Errorf("%s %s: got %d want %d",c.method,c.path,rr.Code,c.status)}
 }
}
var _ http.Handler = Handler(nil,"127.0.0.1:8080","test")

