package database

import (
 "context"
 "database/sql"
 "fmt"
 "net/url"
 "os"
 "path/filepath"
 "strings"
 "sync"

 "github.com/gofrs/flock"
 "github.com/pressly/goose/v3"
 _ "modernc.org/sqlite"
 "timesheet/migrations"
)
var migrationMu sync.Mutex

// Lock is shared by server, backup and restore commands. The OS releases
// the lock when the process exits; the lock file itself is intentionally retained.
func Lock(path string) (*flock.Flock,error) {
 l:=flock.New(path+".lock")
 ok,err:=l.TryLock()
 if err!=nil{return nil,err}
 if !ok{return nil,fmt.Errorf("another Timesheet process is using this database")}
 return l,nil
}
func dsn(path string,readonly bool) (string,error) {
 abs,err:=filepath.Abs(path);if err!=nil{return "",err}
 slash:=filepath.ToSlash(abs)
 if !strings.HasPrefix(slash,"/"){slash="/"+slash}
 u:=url.URL{Scheme:"file",Path:slash}
 q:=u.Query()
 if readonly{q.Set("mode","ro")}else{q.Set("mode","rwc")}
 q.Add("_pragma","foreign_keys(1)")
 q.Add("_pragma","busy_timeout(5000)")
 if !readonly{q.Add("_pragma","synchronous(FULL)")}
 u.RawQuery=q.Encode()
 return u.String(),nil
}
func Open(ctx context.Context,path string,readonly bool) (*sql.DB,error) {
 if readonly {
  st,err:=os.Stat(path);if err!=nil{return nil,err}
  if !st.Mode().IsRegular()||st.Size()==0{return nil,fmt.Errorf("not a valid database file")}
 }
 uri,err:=dsn(path,readonly);if err!=nil{return nil,err}
 db,err:=sql.Open("sqlite",uri);if err!=nil{return nil,err}
 db.SetMaxOpenConns(1);db.SetMaxIdleConns(1)
 fail:=func(e error)(*sql.DB,error){_ = db.Close();return nil,e}
 if err=db.PingContext(ctx);err!=nil{return fail(err)}
 if !readonly {
  var mode string
  if err=db.QueryRowContext(ctx,"PRAGMA journal_mode=WAL").Scan(&mode);err!=nil{return fail(err)}
  if strings.ToLower(mode)!="wal"{return fail(fmt.Errorf("WAL was not enabled: %s",mode))}
 }
 var foreignKeys int
 if err=db.QueryRowContext(ctx,"PRAGMA foreign_keys").Scan(&foreignKeys);err!=nil{return fail(err)}
 if foreignKeys!=1{return fail(fmt.Errorf("foreign_keys is disabled"))}
 return db,nil
}
func Check(ctx context.Context,db *sql.DB) error {
 rows,err:=db.QueryContext(ctx,"PRAGMA integrity_check");if err!=nil{return err}
 var result []string
 for rows.Next(){var v string;if err:=rows.Scan(&v);err!=nil{rows.Close();return err};result=append(result,v)}
 err=rows.Err();rows.Close();if err!=nil{return err}
 if len(result)!=1||result[0]!="ok"{return fmt.Errorf("SQLite integrity check failed")}
 rows,err=db.QueryContext(ctx,"PRAGMA foreign_key_check");if err!=nil{return err}
 defer rows.Close()
 if rows.Next(){return fmt.Errorf("foreign key violation")}
 return rows.Err()
}
func Migrate(ctx context.Context,db *sql.DB) error {
 // Goose uses process-global settings; serialize access in this process.
 migrationMu.Lock();defer migrationMu.Unlock()
 goose.SetBaseFS(migrations.FS)
 if err:=goose.SetDialect("sqlite3");err!=nil{return err}
 return goose.UpContext(ctx,db,".")
}
func CheckApplication(ctx context.Context,db *sql.DB) error {
 var value string
 if err:=db.QueryRowContext(ctx,"SELECT value FROM app_metadata WHERE key='application'").Scan(&value);err!=nil{return fmt.Errorf("not a Timesheet database: %w",err)}
 if value!="timesheet"{return fmt.Errorf("not a Timesheet database")}
 return nil
}
// CheckpointForReplace restores single-file state before replacing an offline DB.
func CheckpointForReplace(ctx context.Context,db *sql.DB) error {
 var busy,logFrames,checkpointed int
 if err:=db.QueryRowContext(ctx,"PRAGMA wal_checkpoint(TRUNCATE)").Scan(&busy,&logFrames,&checkpointed);err!=nil{return err}
 if busy!=0{return fmt.Errorf("database is busy")}
 var mode string
 if err:=db.QueryRowContext(ctx,"PRAGMA journal_mode=DELETE").Scan(&mode);err!=nil{return err}
 if strings.ToLower(mode)!="delete"{return fmt.Errorf("cannot switch journal mode before restore")}
 return nil
}
