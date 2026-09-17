using Sqlite;

namespace Pace {
    public class TestResultItem : Object {
        public int64 id { get; construct set; }
        public int64 timestamp { get; construct set; }
        public string mode { get; construct set; }
        public int mode_limit { get; construct set; }
        public string language { get; construct set; }
        public double wpm { get; construct set; }
        public double raw_wpm { get; construct set; }
        public double accuracy { get; construct set; }
        public double consistency { get; construct set; }
        public double elapsed_seconds { get; construct set; }

        public TestResultItem (int64 id, int64 timestamp, string mode, int mode_limit,
                              string language, double wpm, double raw_wpm, double accuracy,
                              double consistency, double elapsed_seconds) {
            Object (
                id: id,
                timestamp: timestamp,
                mode: mode,
                mode_limit: mode_limit,
                language: language,
                wpm: wpm,
                raw_wpm: raw_wpm,
                accuracy: accuracy,
                consistency: consistency,
                elapsed_seconds: elapsed_seconds
            );
        }
    }

    public class PersonalBestItem : Object {
        public string mode { get; construct set; }
        public int mode_limit { get; construct set; }
        public double wpm { get; construct set; }
        public double accuracy { get; construct set; }

        public PersonalBestItem (string mode, int mode_limit, double wpm, double accuracy) {
            Object (
                mode: mode,
                mode_limit: mode_limit,
                wpm: wpm,
                accuracy: accuracy
            );
        }
    }

    public class StatsStore : Object {
        private static StatsStore? default_instance = null;
        private Database? db = null;

        public static StatsStore get_default () {
            if (default_instance == null) {
                default_instance = new StatsStore ();
            }
            return default_instance;
        }

        public StatsStore (string? custom_path = null) {
            string db_path;
            if (custom_path != null) {
                db_path = custom_path;
            } else {
                string data_dir = GLib.Path.build_filename (GLib.Environment.get_user_data_dir (), "pace");
                GLib.DirUtils.create_with_parents (data_dir, 0755);
                db_path = GLib.Path.build_filename (data_dir, "pace.db");
            }
            init_db (db_path);
        }

        private void init_db (string path) {
            int rc = Database.open (path, out db);
            if (rc != Sqlite.OK) {
                warning ("Failed to open SQLite database at %s: rc=%d", path, rc);
                return;
            }

            string create_schema = 
                "CREATE TABLE IF NOT EXISTS test_results (" +
                "    id INTEGER PRIMARY KEY AUTOINCREMENT," +
                "    timestamp INTEGER NOT NULL," +
                "    mode TEXT NOT NULL," +
                "    mode_limit INTEGER NOT NULL," +
                "    language TEXT NOT NULL," +
                "    wpm REAL NOT NULL," +
                "    raw_wpm REAL NOT NULL," +
                "    accuracy REAL NOT NULL," +
                "    consistency REAL NOT NULL," +
                "    elapsed_seconds REAL NOT NULL," +
                "    correct_chars INTEGER NOT NULL," +
                "    incorrect_chars INTEGER NOT NULL," +
                "    extra_chars INTEGER NOT NULL," +
                "    missed_chars INTEGER NOT NULL" +
                ");" +
                "CREATE INDEX IF NOT EXISTS idx_results_mode ON test_results (mode, mode_limit);";

            char* errmsg = null;
            rc = db.exec (create_schema, null, out errmsg);
            if (rc != Sqlite.OK) {
                warning ("Failed to initialize schema: %s", (string) errmsg);
            }
        }

        public bool record_result (Engine engine, out bool is_personal_best) {
            is_personal_best = false;
            if (db == null) return false;

            string mode_str = (engine.mode == TestMode.WORDS) ? "words" : "time";
            int limit = engine.mode_limit;
            double wpm = engine.get_net_wpm ();
            double raw_wpm = engine.get_raw_wpm ();
            double accuracy = engine.get_accuracy ();
            double consistency = engine.get_consistency ();
            double elapsed = engine.get_elapsed_seconds ();
            var chars = engine.get_character_breakdown ();
            int64 now_sec = (int64) GLib.get_real_time () / 1000000;

            // Check previous PB
            double prev_max = 0.0;
            Statement check_stmt;
            int rc = db.prepare_v2 ("SELECT MAX(wpm) FROM test_results WHERE mode = ? AND mode_limit = ?;", -1, out check_stmt);
            if (rc == Sqlite.OK) {
                check_stmt.bind_text (1, mode_str);
                check_stmt.bind_int (2, limit);
                if (check_stmt.step () == Sqlite.ROW) {
                    if (check_stmt.column_type (0) != Sqlite.NULL) {
                        prev_max = check_stmt.column_double (0);
                    }
                }
            }

            if (wpm > 0.0 && (prev_max <= 0.0 || wpm > prev_max)) {
                is_personal_best = true;
            }

            // Insert new record
            Statement insert_stmt;
            string sql = "INSERT INTO test_results " +
                         "(timestamp, mode, mode_limit, language, wpm, raw_wpm, accuracy, consistency, elapsed_seconds, correct_chars, incorrect_chars, extra_chars, missed_chars) " +
                         "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);";

            rc = db.prepare_v2 (sql, -1, out insert_stmt);
            if (rc != Sqlite.OK) {
                warning ("Failed to prepare insert: %s", db.errmsg ());
                return false;
            }

            insert_stmt.bind_int64 (1, now_sec);
            insert_stmt.bind_text (2, mode_str);
            insert_stmt.bind_int (3, limit);
            insert_stmt.bind_text (4, engine.language);
            insert_stmt.bind_double (5, wpm);
            insert_stmt.bind_double (6, raw_wpm);
            insert_stmt.bind_double (7, accuracy);
            insert_stmt.bind_double (8, consistency);
            insert_stmt.bind_double (9, elapsed);
            insert_stmt.bind_int (10, chars.correct);
            insert_stmt.bind_int (11, chars.incorrect);
            insert_stmt.bind_int (12, chars.extra);
            insert_stmt.bind_int (13, chars.missed);

            rc = insert_stmt.step ();
            if (rc != Sqlite.DONE) {
                warning ("Failed to execute insert: %s", db.errmsg ());
                return false;
            }

            return true;
        }

        public void get_overview_stats (out int total_tests, out double total_time_secs,
                                        out double best_wpm, out double avg_wpm, out double avg_acc) {
            total_tests = 0;
            total_time_secs = 0.0;
            best_wpm = 0.0;
            avg_wpm = 0.0;
            avg_acc = 0.0;

            if (db == null) return;

            Statement stmt;
            string sql = "SELECT COUNT(*), SUM(elapsed_seconds), MAX(wpm), AVG(wpm), AVG(accuracy) FROM test_results;";
            int rc = db.prepare_v2 (sql, -1, out stmt);
            if (rc == Sqlite.OK && stmt.step () == Sqlite.ROW) {
                total_tests = stmt.column_int (0);
                if (stmt.column_type (1) != Sqlite.NULL) {
                    total_time_secs = stmt.column_double (1);
                }
                if (stmt.column_type (2) != Sqlite.NULL) {
                    best_wpm = stmt.column_double (2);
                }
                if (stmt.column_type (3) != Sqlite.NULL) {
                    avg_wpm = stmt.column_double (3);
                }
                if (stmt.column_type (4) != Sqlite.NULL) {
                    avg_acc = stmt.column_double (4);
                }
            }
        }

        public GenericArray<PersonalBestItem> get_personal_bests () {
            var pbs = new GenericArray<PersonalBestItem> ();
            if (db == null) return pbs;

            int[] word_limits = { 10, 25, 50, 100 };
            int[] time_limits = { 15, 30, 60, 120 };

            Statement stmt;
            string sql = "SELECT wpm, accuracy FROM test_results WHERE mode = ? AND mode_limit = ? ORDER BY wpm DESC LIMIT 1;";

            foreach (int wl in word_limits) {
                if (db.prepare_v2 (sql, -1, out stmt) == Sqlite.OK) {
                    stmt.bind_text (1, "words");
                    stmt.bind_int (2, wl);
                    if (stmt.step () == Sqlite.ROW) {
                        pbs.add (new PersonalBestItem ("words", wl, stmt.column_double (0), stmt.column_double (1)));
                    } else {
                        pbs.add (new PersonalBestItem ("words", wl, 0.0, 0.0));
                    }
                }
            }

            foreach (int tl in time_limits) {
                if (db.prepare_v2 (sql, -1, out stmt) == Sqlite.OK) {
                    stmt.bind_text (1, "time");
                    stmt.bind_int (2, tl);
                    if (stmt.step () == Sqlite.ROW) {
                        pbs.add (new PersonalBestItem ("time", tl, stmt.column_double (0), stmt.column_double (1)));
                    } else {
                        pbs.add (new PersonalBestItem ("time", tl, 0.0, 0.0));
                    }
                }
            }

            return pbs;
        }

        public GenericArray<TestResultItem> get_recent_results (int limit = 50) {
            var list = new GenericArray<TestResultItem> ();
            if (db == null) return list;

            Statement stmt;
            string sql = "SELECT id, timestamp, mode, mode_limit, language, wpm, raw_wpm, accuracy, consistency, elapsed_seconds " +
                         "FROM test_results ORDER BY id DESC LIMIT ?;";
            int rc = db.prepare_v2 (sql, -1, out stmt);
            if (rc == Sqlite.OK) {
                stmt.bind_int (1, limit);
                while (stmt.step () == Sqlite.ROW) {
                    list.add (new TestResultItem (
                        stmt.column_int64 (0),
                        stmt.column_int64 (1),
                        stmt.column_text (2),
                        stmt.column_int (3),
                        stmt.column_text (4),
                        stmt.column_double (5),
                        stmt.column_double (6),
                        stmt.column_double (7),
                        stmt.column_double (8),
                        stmt.column_double (9)
                    ));
                }
            }

            return list;
        }

        public void clear_history () {
            if (db == null) return;
            char* errmsg = null;
            db.exec ("DELETE FROM test_results; VACUUM;", null, out errmsg);
        }
    }
}
