package main

import (
 "context"
 "flag"
 "fmt"
 "io"
 "log/slog"
 "os"
 "os/signal"
 "path/filepath"
 "syscall"

 "timesheet/internal/app"
 "timesheet/internal/config"
)
const version="0.1.0-stage0"

func run() error{
 defaultPath,err:=config.DefaultPath();if err!=nil{return err}
 conf:=flag.String("config",defaultPath,"Path to configuration JSON")
 backupOnly:=flag.Bool("backup",false,"Create a database snapshot and exit (server must be stopped)")
 restore:=flag.String("restore","","Restore from a snapshot (server must be stopped)")
 confirm:=flag.Bool("confirm-restore",false,"Confirm replacement of current database")
 showVersion:=flag.Bool("version",false,"Print application version")
 flag.Parse()
 if *showVersion{fmt.Println(version);return nil}
 if *backupOnly&&*restore!=""{return fmt.Errorf("choose either -backup or -restore")}
 if *confirm&&*restore==""{return fmt.Errorf("-confirm-restore requires -restore")}
 c,err:=config.Load(*conf);if err!=nil{return err}
 f,err:=os.OpenFile(filepath.Join(c.LogsDir,"timesheet.log"),os.O_CREATE|os.O_WRONLY|os.O_APPEND,0600);if err!=nil{return err}
 defer f.Close()
 logger:=slog.New(slog.NewJSONHandler(io.MultiWriter(os.Stderr,f),nil))
 ctx,stop:=signal.NotifyContext(context.Background(),os.Interrupt,syscall.SIGTERM);defer stop()
 return app.Run(ctx,c,app.Options{BackupOnly:*backupOnly,RestoreSource:*restore,ConfirmRestore:*confirm,Version:version},logger)
}
func main(){
 if err:=run();err!=nil{fmt.Fprintln(os.Stderr,"Timesheet:",err);os.Exit(1)}
}
