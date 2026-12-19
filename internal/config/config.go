package config

import (
 "encoding/json"
 "errors"
 "fmt"
 "io"
 "net"
 "os"
 "path/filepath"
 "strconv"
 "time"
 _ "time/tzdata"
)

type Config struct {
 ListenAddress string `json:"listen_address"`
 DataDir string `json:"data_dir"`
 BackupDir string `json:"backup_dir"`
 TemplatesDir string `json:"templates_dir"`
 LogsDir string `json:"logs_dir"`
 Timezone string `json:"timezone"`
 BackupRetentionDays int `json:"backup_retention_days"`
}
func Default() Config {
 return Config{"127.0.0.1:8080","data","backups","templates","logs","Europe/Chisinau",30}
}
func DefaultPath() (string,error) {
 exe,err:=os.Executable()
 if err!=nil{return "",err}
 return filepath.Join(filepath.Dir(exe),"config.json"),nil
}
func Load(path string) (Config,error) {
 c:=Default()
 abs,err:=filepath.Abs(path); if err!=nil{return c,err}
 f,err:=os.Open(abs)
 if errors.Is(err,os.ErrNotExist) {
  if err=os.MkdirAll(filepath.Dir(abs),0700);err!=nil{return c,err}
  b,err:=json.MarshalIndent(c,"","  ");if err!=nil{return c,err}
  f,err=os.OpenFile(abs,os.O_CREATE|os.O_EXCL|os.O_WRONLY,0600)
  if err!=nil{return c,err}
  _,writeErr:=f.Write(append(b,'\n'));syncErr:=f.Sync(); closeErr:=f.Close()
  if err=errors.Join(writeErr,syncErr,closeErr);err!=nil{return c,err}
  f,err=os.Open(abs)
 }
 if err!=nil{return c,err}; defer f.Close()
 dec:=json.NewDecoder(f);dec.DisallowUnknownFields()
 if err=dec.Decode(&c);err!=nil{return c,fmt.Errorf("config: %w",err)}
 if err=dec.Decode(new(any));err!=io.EOF{return c,fmt.Errorf("config: trailing JSON data")}
 host,port,err:=net.SplitHostPort(c.ListenAddress)
 if err!=nil{return c,fmt.Errorf("listen_address: %w",err)}
 n,e:=strconv.Atoi(port)
 if host!="127.0.0.1"||e!=nil||n<1||n>65535{return c,fmt.Errorf("only 127.0.0.1 with a valid port is allowed at stage 0")}
 if _,err=time.LoadLocation(c.Timezone);err!=nil{return c,fmt.Errorf("timezone: %w",err)}
 if c.BackupRetentionDays<1||c.BackupRetentionDays>3650{return c,fmt.Errorf("backup_retention_days must be 1..3650")}
 for _,p:=range []*string{&c.DataDir,&c.BackupDir,&c.TemplatesDir,&c.LogsDir}{
  if *p==""{return c,fmt.Errorf("empty directory setting")}
  if !filepath.IsAbs(*p){*p=filepath.Join(filepath.Dir(abs),*p)}
  *p=filepath.Clean(*p)
  if err=os.MkdirAll(*p,0700);err!=nil{return c,err}
  probe,err:=os.CreateTemp(*p,".write-check-");if err!=nil{return c,err}
  name:=probe.Name()
  if err=errors.Join(probe.Close(),os.Remove(name));err!=nil{return c,err}
 }
 if c.DataDir==c.BackupDir{return c,fmt.Errorf("data_dir and backup_dir must differ")}
 return c,nil
}
func (c Config) DBPath() string{return filepath.Join(c.DataDir,"timesheet.db")}
