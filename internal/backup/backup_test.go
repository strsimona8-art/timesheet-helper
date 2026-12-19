package backup

import(
 "context"
 "os"
 "path/filepath"
 "testing"

 "timesheet/internal/database"
)
func TestSnapshotAndRestore(t *testing.T){
 ctx:=context.Background();dir:=t.TempDir();path:=filepath.Join(dir,"original.db")
 db,err:=database.Open(ctx,path,false);if err!=nil{t.Fatal(err)}
 if err=database.Migrate(ctx,db);err!=nil{db.Close();t.Fatal(err)}
 if _,err=db.Exec("INSERT INTO app_metadata VALUES ('test','first')");err!=nil{db.Close();t.Fatal(err)}
 snap,err:=Create(ctx,db,dir,"manual");if err!=nil{db.Close();t.Fatal(err)}
 if _,err=db.Exec("UPDATE app_metadata SET value='second' WHERE key='test'");err!=nil{db.Close();t.Fatal(err)}
 if err=db.Close();err!=nil{t.Fatal(err)}
 lock,err:=database.Lock(path);if err!=nil{t.Fatal(err)};defer lock.Unlock()
 if err=Restore(ctx,snap,path);err!=nil{t.Fatal(err)}
 restored,err:=database.Open(ctx,path,true);if err!=nil{t.Fatal(err)};defer restored.Close()
 var v string
 if err=restored.QueryRow("SELECT value FROM app_metadata WHERE key='test'").Scan(&v);err!=nil||v!="first"{t.Fatal(v,err)}
 if _,err=os.Stat(path+".restore-old");err!=nil{t.Fatal(err)}
}
func TestInvalidRestore(t *testing.T){
 ctx:=context.Background();dir:=t.TempDir()
 path:=filepath.Join(dir,"bad.db")
 if err:=os.WriteFile(path,[]byte("not SQLite"),0600);err!=nil{t.Fatal(err)}
 if err:=Restore(ctx,path,filepath.Join(dir,"original.db"));err==nil{t.Fatal("invalid backup accepted")}
}
