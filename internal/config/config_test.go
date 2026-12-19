package config

import (
 "os"
 "path/filepath"
 "testing"
)
func TestLoadDefaults(t *testing.T){
 path:=filepath.Join(t.TempDir(),"config.json")
 c,err:=Load(path);if err!=nil{t.Fatal(err)}
 if c.ListenAddress!="127.0.0.1:8080"||c.Timezone!="Europe/Chisinau"{t.Fatalf("unexpected config: %+v",c)}
 if !filepath.IsAbs(c.DBPath()){t.Fatal("DB path is relative")}
 c2,err:=Load(path);if err!=nil||c2.DBPath()!=c.DBPath(){t.Fatal(c2,err)}
}
func TestNetworkDisabled(t *testing.T){
 path:=filepath.Join(t.TempDir(),"config.json")
 if err:=os.WriteFile(path,[]byte(`{"listen_address":"0.0.0.0:8080"}`),0600);err!=nil{t.Fatal(err)}
 if _,err:=Load(path);err==nil{t.Fatal("LAN unexpectedly enabled")}
}
func TestInvalidConfig(t *testing.T){
 for _,body:=range []string{`{"unknown":true}`,`{"backup_retention_days":0}`,`{}{}`,`{"timezone":"invalid"}`}{
  path:=filepath.Join(t.TempDir(),"config.json")
  if err:=os.WriteFile(path,[]byte(body),0600);err!=nil{t.Fatal(err)}
  if _,err:=Load(path);err==nil{t.Fatalf("expected invalid config: %s",body)}
 }
}
