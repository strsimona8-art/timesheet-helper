package database

import (
 "context"
 "path/filepath"
 "testing"
)
func TestMigrationAndRestart(t *testing.T){
 ctx:=context.Background();path:=filepath.Join(t.TempDir(),"test.db")
 for i:=0;i<2;i++{
  db,err:=Open(ctx,path,false);if err!=nil{t.Fatal(err)}
  if err=Migrate(ctx,db);err!=nil{db.Close();t.Fatal(err)}
  if err=Check(ctx,db);err!=nil{db.Close();t.Fatal(err)}
  if err=CheckApplication(ctx,db);err!=nil{db.Close();t.Fatal(err)}
  var timeout int
  if err=db.QueryRowContext(ctx,"PRAGMA busy_timeout").Scan(&timeout);err!=nil||timeout!=5000{db.Close();t.Fatalf("busy timeout: %d %v",timeout,err)}
  if i==0{if _,err=db.Exec("INSERT INTO app_metadata VALUES ('test','preserved')");err!=nil{db.Close();t.Fatal(err)}}else{
   var value string;if err=db.QueryRow("SELECT value FROM app_metadata WHERE key='test'").Scan(&value);err!=nil||value!="preserved"{db.Close();t.Fatal(value,err)}
  }
  if err=db.Close();err!=nil{t.Fatal(err)}
 }
}
func TestLock(t *testing.T){
 path:=filepath.Join(t.TempDir(),"test.db")
 a,err:=Lock(path);if err!=nil{t.Fatal(err)};defer a.Unlock()
 b,err:=Lock(path);if err==nil{b.Unlock();t.Fatal("second process lock unexpectedly granted")}
}
