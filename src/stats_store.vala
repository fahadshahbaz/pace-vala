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
        public int correct_chars { get; construct set; default = 0; }
        public int incorrect_chars { get; construct set; default = 0; }
        public int extra_chars { get; construct set; default = 0; }
        public int missed_chars { get; construct set; default = 0; }
        public bool punctuation { get; construct set; default = false; }
        public bool numbers { get; construct set; default = false; }

        public TestResultItem (int64 id, int64 timestamp, string mode, int mode_limit,
                              string language, double wpm, double raw_wpm, double accuracy,
                              double consistency, double elapsed_seconds,
                              int correct_chars = 0, int incorrect_chars = 0,
                              int extra_chars = 0, int missed_chars = 0,
                              bool punctuation = false, bool numbers = false) {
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
                elapsed_seconds: elapsed_seconds,
                correct_chars: correct_chars,
                incorrect_chars: incorrect_chars,
                extra_chars: extra_chars,
                missed_chars: missed_chars,
                punctuation: punctuation,
                numbers: numbers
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

    public class DetailedOverview : Object {
        public int total_tests { get; construct set; default = 0; }
        public double total_time_secs { get; construct set; default = 0.0; }
        public int64 total_words_typed { get; construct set; default = 0; }
        public int current_streak_days { get; construct set; default = 0; }
        public int best_streak_days { get; construct set; default = 0; }
        public double best_wpm { get; construct set; default = 0.0; }
        public double avg_wpm { get; construct set; default = 0.0; }
        public double avg_acc { get; construct set; default = 0.0; }
    }

    public class MomentumStats : Object {
        public double best_wpm { get; construct set; default = 0.0; }
        public double avg_wpm { get; construct set; default = 0.0; }
        public double recent_wpm { get; construct set; default = 0.0; }

        public double best_raw { get; construct set; default = 0.0; }
        public double avg_raw { get; construct set; default = 0.0; }
        public double recent_raw { get; construct set; default = 0.0; }

        public double best_acc { get; construct set; default = 0.0; }
        public double avg_acc { get; construct set; default = 0.0; }
        public double recent_acc { get; construct set; default = 0.0; }

        public double best_con { get; construct set; default = 0.0; }
        public double avg_con { get; construct set; default = 0.0; }
        public double recent_con { get; construct set; default = 0.0; }

        public int total_completed { get; construct set; default = 0; }
        public int recent_completed { get; construct set; default = 0; }
    }

    public class DayActivityItem : Object {
        public string date_str { get; construct set; default = ""; }
        public int count { get; construct set; default = 0; }
        public int day_of_week { get; construct set; default = 0; } // 0=Mon..6=Sun
        public int week_index { get; construct set; default = 0; }
        public bool is_future { get; construct set; default = false; }
        public int month { get; construct set; default = 0; }
    }

    public class StatsStore : Object {
        private static StatsStore? default_instance = null;
        private Database? db = null;
        public string db_path { get; private set; }

        public static StatsStore get_default () {
            if (default_instance == null) {
                default_instance = new StatsStore ();
            }
            return default_instance;
        }

        public static void set_default_instance (StatsStore? instance) {
            default_instance = instance;
        }

        public StatsStore (string? custom_path = null) {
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

            char* errmsg = null;
            db.exec ("PRAGMA journal_mode = WAL; PRAGMA synchronous = NORMAL;", null, out errmsg);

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
                "    missed_chars INTEGER NOT NULL," +
                "    punctuation INTEGER NOT NULL DEFAULT 0," +
                "    numbers INTEGER NOT NULL DEFAULT 0" +
                ");" +
                "CREATE INDEX IF NOT EXISTS idx_results_mode ON test_results (mode, mode_limit);" +
                "CREATE INDEX IF NOT EXISTS idx_results_timestamp ON test_results (timestamp);";

            rc = db.exec (create_schema, null, out errmsg);
            if (rc != Sqlite.OK) {
                warning ("Failed to initialize schema: %s", (string) errmsg);
                return;
            }

            ensure_column_exists ("punctuation", "INTEGER NOT NULL DEFAULT 0");
            ensure_column_exists ("numbers", "INTEGER NOT NULL DEFAULT 0");
            db.exec ("CREATE INDEX IF NOT EXISTS idx_results_mode_lang_mods ON test_results (mode, mode_limit, language, punctuation, numbers);", null, out errmsg);
        }

        private void ensure_column_exists (string col_name, string col_def) {
            if (db == null) return;
            bool found = false;
            Statement stmt;
            if (db.prepare_v2 ("PRAGMA table_info(test_results);", -1, out stmt) == Sqlite.OK) {
                while (stmt.step () == Sqlite.ROW) {
                    if (stmt.column_text (1) == col_name) {
                        found = true;
                        break;
                    }
                }
            }
            if (!found) {
                char* errmsg = null;
                int rc = db.exec ("ALTER TABLE test_results ADD COLUMN %s %s;".printf (col_name, col_def), null, out errmsg);
                if (rc != Sqlite.OK) {
                    warning ("Failed to add column %s: %s", col_name, (string) errmsg);
                }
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

            int punc_int = engine.punctuation_enabled ? 1 : 0;
            int num_int = engine.numbers_enabled ? 1 : 0;

            // Check previous PB for matching mode, limit, language, and modifiers
            double prev_max = 0.0;
            Statement check_stmt;
            int rc = db.prepare_v2 (
                "SELECT MAX(wpm) FROM test_results WHERE mode = ? AND mode_limit = ? AND language = ? AND punctuation = ? AND numbers = ?;",
                -1, out check_stmt
            );
            if (rc == Sqlite.OK) {
                check_stmt.bind_text (1, mode_str);
                check_stmt.bind_int (2, limit);
                check_stmt.bind_text (3, engine.language);
                check_stmt.bind_int (4, punc_int);
                check_stmt.bind_int (5, num_int);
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
                         "(timestamp, mode, mode_limit, language, wpm, raw_wpm, accuracy, consistency, elapsed_seconds, correct_chars, incorrect_chars, extra_chars, missed_chars, punctuation, numbers) " +
                         "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);";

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
            insert_stmt.bind_int (14, punc_int);
            insert_stmt.bind_int (15, num_int);

            rc = insert_stmt.step ();
            if (rc != Sqlite.DONE) {
                warning ("Failed to execute insert: %s", db.errmsg ());
                return false;
            }

            return true;
        }

        public void get_overview_stats (out int total_tests, out double total_time_secs,
                                        out double best_wpm, out double avg_wpm, out double avg_acc) {
            var o = get_detailed_overview ();
            total_tests = o.total_tests;
            total_time_secs = o.total_time_secs;
            best_wpm = o.best_wpm;
            avg_wpm = o.avg_wpm;
            avg_acc = o.avg_acc;
        }

        public DetailedOverview get_detailed_overview () {
            var o = new DetailedOverview ();
            if (db == null) return o;

            Statement stmt;
            string sql = "SELECT COUNT(*), SUM(elapsed_seconds), SUM(correct_chars), MAX(wpm), AVG(wpm), AVG(accuracy) FROM test_results;";
            if (db.prepare_v2 (sql, -1, out stmt) == Sqlite.OK && stmt.step () == Sqlite.ROW) {
                o.total_tests = stmt.column_int (0);
                if (stmt.column_type (1) != Sqlite.NULL) {
                    o.total_time_secs = stmt.column_double (1);
                }
                if (stmt.column_type (2) != Sqlite.NULL) {
                    o.total_words_typed = (int64) (stmt.column_int64 (2) / 5);
                }
                if (stmt.column_type (3) != Sqlite.NULL) {
                    o.best_wpm = stmt.column_double (3);
                }
                if (stmt.column_type (4) != Sqlite.NULL) {
                    o.avg_wpm = stmt.column_double (4);
                }
                if (stmt.column_type (5) != Sqlite.NULL) {
                    o.avg_acc = stmt.column_double (5);
                }
            }

            int cur_streak = 0;
            int max_streak = 0;
            calculate_streaks (out cur_streak, out max_streak);
            o.current_streak_days = cur_streak;
            o.best_streak_days = max_streak;

            return o;
        }

        public MomentumStats get_momentum_stats () {
            var m = new MomentumStats ();
            if (db == null) return m;

            // 1. Lifetime aggregates
            Statement stmt;
            string sql_life = "SELECT COUNT(*), MAX(wpm), AVG(wpm), MAX(raw_wpm), AVG(raw_wpm), MAX(accuracy), AVG(accuracy), MAX(consistency), AVG(consistency) FROM test_results;";
            if (db.prepare_v2 (sql_life, -1, out stmt) == Sqlite.OK && stmt.step () == Sqlite.ROW) {
                m.total_completed = stmt.column_int (0);
                if (m.total_completed > 0) {
                    m.best_wpm = stmt.column_double (1);
                    m.avg_wpm = stmt.column_double (2);
                    m.best_raw = stmt.column_double (3);
                    m.avg_raw = stmt.column_double (4);
                    m.best_acc = stmt.column_double (5);
                    m.avg_acc = stmt.column_double (6);
                    m.best_con = stmt.column_double (7);
                    m.avg_con = stmt.column_double (8);
                }
            }

            // 2. Recent 10 tests
            string sql_recent = "SELECT COUNT(*), AVG(wpm), AVG(raw_wpm), AVG(accuracy), AVG(consistency) FROM (SELECT wpm, raw_wpm, accuracy, consistency FROM test_results ORDER BY id DESC LIMIT 10);";
            if (db.prepare_v2 (sql_recent, -1, out stmt) == Sqlite.OK && stmt.step () == Sqlite.ROW) {
                m.recent_completed = stmt.column_int (0);
                if (m.recent_completed > 0) {
                    m.recent_wpm = stmt.column_double (1);
                    m.recent_raw = stmt.column_double (2);
                    m.recent_acc = stmt.column_double (3);
                    m.recent_con = stmt.column_double (4);
                }
            }

            return m;
        }

        public GenericArray<DayActivityItem> get_daily_activity (int num_weeks, out int total_period_tests) {
            total_period_tests = 0;
            var list = new GenericArray<DayActivityItem> ();
            if (db == null) return list;

            var now = new GLib.DateTime.now_local ();
            var today_start = new GLib.DateTime.local (now.get_year (), now.get_month (), now.get_day_of_month (), 0, 0, 0);
            int dow_today = today_start.get_day_of_week () - 1; // 0=Mon..6=Sun
            int days_until_sun = 6 - dow_today;
            var grid_end = today_start.add_days (days_until_sun);
            int total_days = num_weeks * 7;
            var grid_start = grid_end.add_days (-(total_days - 1));

            int64 start_ts = grid_start.to_unix ();

            var counts_map = new HashTable<string, int> (str_hash, str_equal);
            Statement stmt;
            string sql = "SELECT date(timestamp, 'unixepoch', 'localtime') AS day, COUNT(*) FROM test_results WHERE timestamp >= ? GROUP BY day;";
            if (db.prepare_v2 (sql, -1, out stmt) == Sqlite.OK) {
                stmt.bind_int64 (1, start_ts);
                while (stmt.step () == Sqlite.ROW) {
                    string d = stmt.column_text (0);
                    int cnt = stmt.column_int (1);
                    counts_map.insert (d, cnt);
                    total_period_tests += cnt;
                }
            }

            var iter_dt = grid_start;

            for (int w = 0; w < num_weeks; w++) {
                for (int dow = 0; dow < 7; dow++) {
                    string d_str = iter_dt.format ("%Y-%m-%d");
                    int c = counts_map.contains (d_str) ? counts_map.get (d_str) : 0;
                    bool is_fut = (iter_dt.compare (today_start) > 0);

                    var item = new DayActivityItem ();
                    item.date_str = d_str;
                    item.count = c;
                    item.day_of_week = dow;
                    item.week_index = w;
                    item.is_future = is_fut;
                    item.month = iter_dt.get_month ();
                    list.add (item);

                    iter_dt = iter_dt.add_days (1);
                }
            }

            return list;
        }

        private void calculate_streaks (out int current_streak, out int best_streak) {
            current_streak = 0;
            best_streak = 0;
            if (db == null) return;

            Statement stmt;
            string sql = "SELECT DISTINCT date(timestamp, 'unixepoch', 'localtime') AS day FROM test_results ORDER BY date(timestamp, 'unixepoch', 'localtime') ASC;";
            int rc = db.prepare_v2 (sql, -1, out stmt);
            if (rc != Sqlite.OK) return;

            var days = new GenericArray<string> ();
            while (stmt.step () == Sqlite.ROW) {
                days.add (stmt.column_text (0));
            }
            if (days.length == 0) return;

            // 1. Calculate best streak across all history
            int max_s = 1;
            int cur_s = 1;
            for (int i = 1; i < (int) days.length; i++) {
                var prev_dt = parse_iso_date (days[i - 1]);
                var curr_dt = parse_iso_date (days[i]);
                if (prev_dt != null && curr_dt != null) {
                    var next_expected = prev_dt.add_days (1);
                    if (next_expected.format ("%Y-%m-%d") == days[i]) {
                        cur_s++;
                        if (cur_s > max_s) max_s = cur_s;
                    } else if (days[i] != days[i - 1]) {
                        cur_s = 1;
                    }
                }
            }
            best_streak = max_s;

            // 2. Calculate current streak (linear reverse pass)
            var now = new GLib.DateTime.now_local ();
            string today_str = now.format ("%Y-%m-%d");
            string yest_str = now.add_days (-1).format ("%Y-%m-%d");

            int last_idx = (int) days.length - 1;
            string latest_day = days[last_idx];

            if (latest_day != today_str && latest_day != yest_str) {
                current_streak = 0;
                return;
            }

            int active_streak = 1;
            var expected_prev = parse_iso_date (latest_day);
            if (expected_prev != null) {
                for (int i = last_idx - 1; i >= 0; i--) {
                    var prev_target = expected_prev.add_days (-1).format ("%Y-%m-%d");
                    if (days[i] == prev_target) {
                        active_streak++;
                        expected_prev = parse_iso_date (days[i]);
                    } else if (days[i] == days[i + 1]) {
                        continue;
                    } else {
                        break;
                    }
                }
            }
            current_streak = active_streak;
            if (current_streak > best_streak) {
                best_streak = current_streak;
            }
        }

        public static GLib.DateTime? parse_iso_date (string date_str) {
            return (date_str.length == 10)
                ? new GLib.DateTime.local (int.parse (date_str[0:4]), int.parse (date_str[5:7]), int.parse (date_str[8:10]), 0, 0, 0)
                : null;
        }

        public GenericArray<PersonalBestItem> get_personal_bests () {
            var pbs = new GenericArray<PersonalBestItem> ();
            if (db == null) return pbs;

            int[] word_limits = { 10, 25, 50, 100 };
            int[] time_limits = { 15, 30, 60, 120 };

            var bests_map = new HashTable<string, PersonalBestItem> (str_hash, str_equal);

            string sql = "SELECT mode, mode_limit, wpm, accuracy FROM (" +
                         "    SELECT mode, mode_limit, wpm, accuracy, " +
                         "           ROW_NUMBER() OVER (PARTITION BY mode, mode_limit ORDER BY wpm DESC) as rn " +
                         "    FROM test_results" +
                         ") WHERE rn = 1;";

            Statement stmt;
            if (db.prepare_v2 (sql, -1, out stmt) == Sqlite.OK) {
                while (stmt.step () == Sqlite.ROW) {
                    string m = stmt.column_text (0);
                    int l = stmt.column_int (1);
                    double wpm = stmt.column_double (2);
                    double acc = stmt.column_double (3);
                    string key = "%s_%d".printf (m, l);
                    bests_map.insert (key, new PersonalBestItem (m, l, wpm, acc));
                }
            }

            foreach (int wl in word_limits) {
                string k = "words_%d".printf (wl);
                if (bests_map.contains (k)) {
                    pbs.add (bests_map.get (k));
                } else {
                    pbs.add (new PersonalBestItem ("words", wl, 0.0, 0.0));
                }
            }

            foreach (int tl in time_limits) {
                string k = "time_%d".printf (tl);
                if (bests_map.contains (k)) {
                    pbs.add (bests_map.get (k));
                } else {
                    pbs.add (new PersonalBestItem ("time", tl, 0.0, 0.0));
                }
            }

            return pbs;
        }

        public double get_best_wpm_for (string mode, int mode_limit, string? language = null, bool punctuation = false, bool numbers = false) {
            if (db == null) return 0.0;
            Statement stmt;
            if (language != null) {
                string sql = "SELECT MAX(wpm) FROM test_results WHERE mode = ? AND mode_limit = ? AND language = ? AND punctuation = ? AND numbers = ?;";
                if (db.prepare_v2 (sql, -1, out stmt) == Sqlite.OK) {
                    stmt.bind_text (1, mode);
                    stmt.bind_int (2, mode_limit);
                    stmt.bind_text (3, language);
                    stmt.bind_int (4, punctuation ? 1 : 0);
                    stmt.bind_int (5, numbers ? 1 : 0);
                    if (stmt.step () == Sqlite.ROW && stmt.column_type (0) != Sqlite.NULL) {
                        return stmt.column_double (0);
                    }
                }
            } else {
                string sql = "SELECT MAX(wpm) FROM test_results WHERE mode = ? AND mode_limit = ?;";
                if (db.prepare_v2 (sql, -1, out stmt) == Sqlite.OK) {
                    stmt.bind_text (1, mode);
                    stmt.bind_int (2, mode_limit);
                    if (stmt.step () == Sqlite.ROW && stmt.column_type (0) != Sqlite.NULL) {
                        return stmt.column_double (0);
                    }
                }
            }
            return 0.0;
        }

        public GenericArray<TestResultItem> get_recent_results (int limit = 50) {
            int total = 0;
            return get_filtered_results ("all", limit, 0, out total);
        }

        public GenericArray<TestResultItem> get_filtered_results (string filter_mode, int limit, int offset, out int total_filtered) {
            total_filtered = 0;
            var list = new GenericArray<TestResultItem> ();
            if (db == null) return list;

            string count_sql;
            string query_sql;
            if (filter_mode == "words") {
                count_sql = "SELECT COUNT(*) FROM test_results WHERE mode = 'words';";
                query_sql = "SELECT id, timestamp, mode, mode_limit, language, wpm, raw_wpm, accuracy, consistency, elapsed_seconds, correct_chars, incorrect_chars, extra_chars, missed_chars, punctuation, numbers FROM test_results WHERE mode = 'words' ORDER BY id DESC LIMIT ? OFFSET ?;";
            } else if (filter_mode == "time") {
                count_sql = "SELECT COUNT(*) FROM test_results WHERE mode = 'time';";
                query_sql = "SELECT id, timestamp, mode, mode_limit, language, wpm, raw_wpm, accuracy, consistency, elapsed_seconds, correct_chars, incorrect_chars, extra_chars, missed_chars, punctuation, numbers FROM test_results WHERE mode = 'time' ORDER BY id DESC LIMIT ? OFFSET ?;";
            } else {
                count_sql = "SELECT COUNT(*) FROM test_results;";
                query_sql = "SELECT id, timestamp, mode, mode_limit, language, wpm, raw_wpm, accuracy, consistency, elapsed_seconds, correct_chars, incorrect_chars, extra_chars, missed_chars, punctuation, numbers FROM test_results ORDER BY id DESC LIMIT ? OFFSET ?;";
            }

            Statement c_stmt;
            if (db.prepare_v2 (count_sql, -1, out c_stmt) == Sqlite.OK && c_stmt.step () == Sqlite.ROW) {
                total_filtered = c_stmt.column_int (0);
            }

            Statement q_stmt;
            if (db.prepare_v2 (query_sql, -1, out q_stmt) == Sqlite.OK) {
                q_stmt.bind_int (1, limit);
                q_stmt.bind_int (2, offset);
                while (q_stmt.step () == Sqlite.ROW) {
                    list.add (new TestResultItem (
                        q_stmt.column_int64 (0),
                        q_stmt.column_int64 (1),
                        q_stmt.column_text (2),
                        q_stmt.column_int (3),
                        q_stmt.column_text (4),
                        q_stmt.column_double (5),
                        q_stmt.column_double (6),
                        q_stmt.column_double (7),
                        q_stmt.column_double (8),
                        q_stmt.column_double (9),
                        q_stmt.column_int (10),
                        q_stmt.column_int (11),
                        q_stmt.column_int (12),
                        q_stmt.column_int (13),
                        q_stmt.column_int (14) != 0,
                        q_stmt.column_int (15) != 0
                    ));
                }
            }

            return list;
        }

        public bool export_csv (out string export_path, out int count) {
            export_path = "";
            count = 0;
            if (db == null) return false;

            string download_dir = GLib.Environment.get_user_special_dir (GLib.UserDirectory.DOWNLOAD);
            if (download_dir == null || download_dir.length == 0) {
                download_dir = GLib.Environment.get_home_dir ();
            }

            var now = new GLib.DateTime.now_local ();
            string filename = "pace_stats_%s.csv".printf (now.format ("%Y%m%d_%H%M%S"));
            export_path = GLib.Path.build_filename (download_dir, filename);

            var file = GLib.File.new_for_path (export_path);
            try {
                if (file.query_exists ()) file.delete ();
                var os = file.create (GLib.FileCreateFlags.NONE);
                var dos = new GLib.DataOutputStream (os);

                dos.put_string ("id,timestamp,date,mode,mode_limit,language,punctuation,numbers,wpm,raw_wpm,accuracy,consistency,elapsed_seconds,correct_chars,incorrect_chars,extra_chars,missed_chars\n");

                Statement stmt;
                string sql = "SELECT id, timestamp, mode, mode_limit, language, punctuation, numbers, wpm, raw_wpm, accuracy, consistency, elapsed_seconds, correct_chars, incorrect_chars, extra_chars, missed_chars FROM test_results ORDER BY id ASC;";
                if (db.prepare_v2 (sql, -1, out stmt) == Sqlite.OK) {
                    while (stmt.step () == Sqlite.ROW) {
                        int64 id = stmt.column_int64 (0);
                        int64 ts = stmt.column_int64 (1);
                        var dt = new GLib.DateTime.from_unix_local (ts);
                        string date_str = dt.format ("%Y-%m-%d %H:%M:%S");
                        string mode = stmt.column_text (2);
                        int limit = stmt.column_int (3);
                        string lang = stmt.column_text (4);
                        int punc = stmt.column_int (5);
                        int num = stmt.column_int (6);
                        double wpm = stmt.column_double (7);
                        double raw_wpm = stmt.column_double (8);
                        double acc = stmt.column_double (9);
                        double con = stmt.column_double (10);
                        double elapsed = stmt.column_double (11);
                        int cor = stmt.column_int (12);
                        int inc = stmt.column_int (13);
                        int ext = stmt.column_int (14);
                        int mis = stmt.column_int (15);

                        string line = "%s,%s,\"%s\",\"%s\",%d,\"%s\",%d,%d,%.2f,%.2f,%.2f,%.2f,%.2f,%d,%d,%d,%d\n".printf (
                            id.to_string (), ts.to_string (), date_str, mode, limit, lang, punc, num, wpm, raw_wpm, acc, con, elapsed, cor, inc, ext, mis
                        );
                        dos.put_string (line);
                        count++;
                    }
                }

                dos.close ();
                return true;
            } catch (GLib.Error e) {
                warning ("Failed to export CSV: %s", e.message);
                return false;
            }
        }

        public void clear_history () {
            if (db == null) return;
            char* errmsg = null;
            db.exec ("DELETE FROM test_results; VACUUM;", null, out errmsg);
        }
    }
}
