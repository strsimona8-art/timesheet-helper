package backup

import (
 "context"
 "database/sql"
 "errors"
 "fmt"
 "os"
 "path/filepath"
 "strings"
 "time"

 "timesheet/internal/database"
)

func Verify(ctx context.Context,path string,requireApp bool) error {
 db,err:=database.Open(ctx,path,true);if err!=nil{return err}
 defer db.Close()
 if err=database.Check(ctx,db);err!=nil{return err}
 if requireApp{return database.CheckApplication(ctx,db)}
 return nil
}
// Snapshot uses SQLite VACUUM INTO rather than copying a live WAL database.
// destination must not already exist.
func Snapshot(ctx context.Context,db *sql.DB,destination string) error {
 if _,err:=os.Lstat(destination);err==nil{return fmt.Errorf("backup destination already exists")}else if !errors.Is(err,os.ErrNotExist){return err}
 if _,err:=db.ExecContext(ctx,"VACUUM INTO ?",destination);err!=nil{_ = os.Remove(destination);return err}
 if err:=os.Chmod(destination,0600);err!=nil{_ = os.Remove(destination);return err}
 if err:=Verify(ctx,destination,false);err!=nil{_ = os.Remove(destination);return err}
 f,err:=os.OpenFile(destination,os.O_RDWR,0600);if err!=nil{return err}
 return errors.Join(f.Sync(),f.Close())
}
func Create(ctx context.Context,db *sql.DB,dir,prefix string)(string,error){
 tmp,err:=os.CreateTemp(dir,prefix+"-*.db");if err!=nil{return "",err}
 name:=tmp.Name()
 if err=errors.Join(tmp.Close(),os.Remove(name));err!=nil{return "",err}
 if err=Snapshot(ctx,db,name);err!=nil{return "",err}
 return name,nil
}
func PruneAuto(dir string,days int) error {
 entries,err:=os.ReadDir(dir);if err!=nil{return err}
 cutoff:=time.Now().AddDate(0,0,-days)
 for _,entry:=range entries{
  if !strings.HasPrefix(entry.Name(),"auto-")||!strings.HasSuffix(entry.Name(),".db")||!entry.Type().IsRegular(){continue}
  info,err:=entry.Info();if err!=nil{return err}
  if info.ModTime().Before(cutoff){if err=os.Remove(filepath.Join(dir,entry.Name()));err!=nil{return err}}
 }
 return nil
}
// Restore must be called with the application's exclusive DB lock held.
// The original is kept as .restore-old until the caller verifies the new DB.
func Restore(ctx context.Context,source,target string) error {
 sourceAbs,err:=filepath.Abs(source);if err!=nil{return err}
 targetAbs,err:=filepath.Abs(target);if err!=nil{return err}
 if sourceAbs==targetAbs{return fmt.Errorf("source and target must differ")}
 if err=Verify(ctx,sourceAbs,true);err!=nil{return err}
 rollback:=targetAbs+".restore-old"
 if _,e:=os.Lstat(rollback);e==nil{return fmt.Errorf("resolve previous restore first: %s",rollback)}else if !errors.Is(e,os.ErrNotExist){return e}
 src,err:=database.Open(ctx,sourceAbs,true);if err!=nil{return err}
 stage,err:=Create(ctx,src,filepath.Dir(targetAbs),"restore-stage")
 closeErr:=src.Close()
 if err=errors.Join(err,closeErr);err!=nil{return err}
 defer os.Remove(stage)
 if err=Verify(ctx,stage,true);err!=nil{return err}
 exists:=false
 if _,err=os.Stat(targetAbs);err==nil{
  exists=true
  old,err:=database.Open(ctx,targetAbs,false);if err!=nil{return err}
  checkpointErr:=database.CheckpointForReplace(ctx,old);closeErr:=old.Close()
  if err=errors.Join(checkpointErr,closeErr);err!=nil{return err}
  // Never replace while stale WAL or journal files exist.
  for _,suffix:=range []string{"-wal","-shm","-journal"}{
   if _,e:=os.Lstat(targetAbs+suffix);e==nil{return fmt.Errorf("sidecar still present: %s",suffix)}else if !errors.Is(e,os.ErrNotExist){return e}
  }
  if err=os.Rename(targetAbs,rollback);err!=nil{return err}
 }else if !errors.Is(err,os.ErrNotExist){return err}else{
  for _,suffix:=range []string{"-wal","-shm","-journal"}{
   if _,e:=os.Lstat(targetAbs+suffix);e==nil{return fmt.Errorf("orphan database sidecar: %s",suffix)}else if !errors.Is(e,os.ErrNotExist){return e}
  }
 }
 if err=os.Rename(stage,targetAbs);err!=nil{
  if exists{return errors.Join(err,os.Rename(rollback,targetAbs))}
  return err
 }
 if err=Verify(ctx,targetAbs,true);err!=nil{
  if exists{
   failed:=targetAbs+".restore-failed"
   if _,e:=os.Lstat(failed);!errors.Is(e,os.ErrNotExist){return errors.Join(err,fmt.Errorf("preserve files and recover manually"))}
   if e:=os.Rename(targetAbs,failed);e!=nil{return errors.Join(err,e)}
   return errors.Join(err,os.Rename(rollback,targetAbs))
  }
  return err
 }
 // Keep the old file deliberately; next restore requires archiving it manually.
 return nil
}
