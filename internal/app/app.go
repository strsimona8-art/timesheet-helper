package app

import (
 "context"
 "database/sql"
 "errors"
 "fmt"
 "log/slog"
 "net"
 "net/http"
 "os"
 "time"

 "timesheet/internal/backup"
 "timesheet/internal/config"
 "timesheet/internal/database"
 "timesheet/internal/httpserver"
)

type Options struct {
 BackupOnly bool
 RestoreSource string
 ConfirmRestore bool
 Version string
}

// Run manages the same process lock for all operations, including restore.
func Run(ctx context.Context,c config.Config,opt Options,logger *slog.Logger) error {
 path:=c.DBPath()
 lock,err:=database.Lock(path);if err!=nil{return err}
 defer lock.Unlock()
 startup,cancel:=context.WithTimeout(ctx,5*time.Minute);defer cancel()
 if opt.RestoreSource!="" {
  if !opt.ConfirmRestore{return fmt.Errorf("restore requires -confirm-restore")}
  if err:=backup.Restore(startup,opt.RestoreSource,path);err!=nil{return err}
  logger.Info("restore complete","database",path,"old_database",path+".restore-old")
  return nil
 }
 st,statErr:=os.Stat(path)
 if statErr!=nil&&!errors.Is(statErr,os.ErrNotExist){return statErr}
 if errors.Is(statErr,os.ErrNotExist){
  if _,err:=os.Stat(path+".restore-old");err==nil{return fmt.Errorf("incomplete restore detected; recover original database before startup")}else if !errors.Is(err,os.ErrNotExist){return err}
  if opt.BackupOnly{return fmt.Errorf("database does not exist")}
 }
 existing:=statErr==nil&&st.Size()>0
 db,err:=database.Open(startup,path,false);if err!=nil{return err}
 defer db.Close()
 if err=database.Check(startup,db);err!=nil{return err}
 if opt.BackupOnly {
  if err=database.CheckApplication(startup,db);err!=nil{return err}
  dest,err:=backup.Create(startup,db,c.BackupDir,"manual");if err!=nil{return err}
  logger.Info("backup created","file",dest)
  return nil
 }
 if existing {
  // A conservative pre-migration backup on each existing-DB startup.
  dest,err:=backup.Create(startup,db,c.BackupDir,"auto");if err!=nil{return fmt.Errorf("pre-migration backup: %w",err)}
  logger.Info("pre-migration backup","file",dest)
  if err=checkExistingApplication(startup,db);err!=nil{return err}
 }
 if err=database.Migrate(startup,db);err!=nil{return fmt.Errorf("migration: %w",err)}
 if err=database.Check(startup,db);err!=nil{return err}
 if err=database.CheckApplication(startup,db);err!=nil{return err}
 if err=backup.PruneAuto(c.BackupDir,c.BackupRetentionDays);err!=nil{logger.Warn("backup retention cleanup failed","error",err)}
 cancel()
 server:=httpserver.New(db,c.ListenAddress,opt.Version)
 listener,err:=net.Listen("tcp",c.ListenAddress);if err!=nil{return err}
 defer listener.Close()
 logger.Info("server running","url","http://"+c.ListenAddress,"database",path)
 result:=make(chan error,1)
 go func(){result<-server.Serve(listener)}()
 select{
 case err=<-result:
  if errors.Is(err,http.ErrServerClosed){return nil}
  return err
 case <-ctx.Done():
  closeCtx,closeCancel:=context.WithTimeout(context.Background(),15*time.Second);defer closeCancel()
  if err=server.Shutdown(closeCtx);err!=nil{_ = server.Close();return err}
  err=<-result
  if errors.Is(err,http.ErrServerClosed){return nil}
  return err
 }
}
// Only initialize empty DBs, or a DB interrupted during the first Goose migration.
func checkExistingApplication(ctx context.Context,db *sql.DB) error {
 var metadata,other int
 if err:=db.QueryRowContext(ctx,"SELECT count(*) FROM sqlite_master WHERE type='table' AND name='app_metadata'").Scan(&metadata);err!=nil{return err}
 if metadata>0{return database.CheckApplication(ctx,db)}
 if err:=db.QueryRowContext(ctx,"SELECT count(*) FROM sqlite_master WHERE type='table' AND name NOT IN ('goose_db_version','sqlite_sequence')").Scan(&other);err!=nil{return err}
 if other>0{return fmt.Errorf("existing file does not belong to Timesheet")}
 return nil
}
