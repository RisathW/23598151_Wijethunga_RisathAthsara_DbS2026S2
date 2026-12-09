import java.io.BufferedReader;
import java.io.Console;
import java.io.File;
import java.io.FileInputStream;
import java.io.IOException;
import java.io.InputStreamReader;
import java.io.PrintStream;
import java.io.UnsupportedEncodingException;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.ResultSetMetaData;
import java.sql.SQLException;
import java.sql.Statement;
import java.sql.Types;

// Part 5: connects to the database with JDBC, runs queries and
// procedures, and does INSERT / UPDATE / DELETE
public class Main
{
    // settings and fixed values used by the program
    private static final int MAX_ROWS = 15;
    private static final int DEFAULT_PORT = 3306;
    private static final int EXIT_DB_ERROR = 1;
    private static final int EXIT_USAGE = 2;
    private static final int COLUMN_GAP = 2;

    private static final int BASE_YEAR = 2019;
    private static final int COMPARE_YEAR = 2024;
    private static final int BUSY_MIN_ARRIVALS = 50000;

    // positions of the ? placeholders in a statement
    private static final int FIRST = 1;
    private static final int SECOND = 2;
    private static final int THIRD = 3;
    private static final int OPTION_PAIR = 2;

    // SQL commands of a transaction (lecture L10)
    private static final String SQL_START = "START TRANSACTION";
    private static final String SQL_COMMIT = "COMMIT";
    private static final String SQL_ROLLBACK = "ROLLBACK";

    // text typed for each menu choice
    private static final String CHOICE_SUMMARY = "1";
    private static final String CHOICE_TOP = "2";
    private static final String CHOICE_INSERT = "3";
    private static final String CHOICE_UPDATE = "4";
    private static final String CHOICE_DELETE = "5";
    private static final String CHOICE_ONE_QUERY = "6";
    private static final String CHOICE_ALL_QUERIES = "7";
    private static final String CHOICE_LOAD = "8";
    private static final String CHOICE_QUIT = "0";

    // CSV loading: files, INSERT statements and column types
    // (I = whole number, N = whole number or empty, S = text, D = m/d/yyyy)
    private static final String DEFAULT_DATA_DIR = "data";
    private static final int BATCH_SIZE = 1000;
    private static final int DATE_PARTS = 3;
    private static final int TABLE_COUNT = 7;
    private static final int LABEL_WIDTH = 16;
    private static final String[] LOAD_TABLES =
    {
        "region", "country", "bloc", "country_bloc", "month_ref",
        "data_source", "arrival_record"
    };
    private static final String[] LOAD_TYPES =
    {
        "ISSN", "ISI", "ISSS", "II", "ISIIS", "ISSSSIISD", "IIIII"
    };
    private static final String[] LOAD_SQL =
    {
        "INSERT INTO region (region_id, region_name, region_level, "
            + "parent_region_id) VALUES (?, ?, ?, ?)",
        "INSERT INTO country (country_id, country_name, region_id) "
            + "VALUES (?, ?, ?)",
        "INSERT INTO bloc (bloc_id, bloc_code, bloc_name, bloc_type) "
            + "VALUES (?, ?, ?, ?)",
        "INSERT INTO country_bloc (country_id, bloc_id) VALUES (?, ?)",
        "INSERT INTO month_ref (month_no, month_name, quarter_no, "
            + "days_in_month, monsoon) VALUES (?, ?, ?, ?, ?)",
        "INSERT INTO data_source (source_id, source_name, publisher, "
            + "source_url, file_name, coverage_year, months_covered, "
            + "coverage, retrieved_date) "
            + "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)",
        "INSERT INTO arrival_record (country_id, record_year, "
            + "record_month, arrivals, source_id) VALUES (?, ?, ?, ?, ?)"
    };

    // text of the menu
    private static final String MENU =
        "\n 1  Procedure: country summary\n"
        + " 2  Procedure: top markets\n"
        + " 3  INSERT an arrival record\n"
        + " 4  UPDATE an arrival record\n"
        + " 5  DELETE an arrival record\n"
        + " 6  Part 3 queries: choose one (Q1 - Q10)\n"
        + " 7  Part 3 queries: run all ten\n"
        + " 8  Load the CSV files into the tables\n"
        + " 0  Quit";

    // SQL of the Part 3 queries (Q1, Q6, Q7, Q9)
    private static final String SQL_Q1 =
        "SELECT c.country_name, a.record_year, a.record_month, "
        + "a.arrivals, "
        + "ROUND(a.arrivals / (m.days_in_month + (m.month_no = 2 "
        + "AND MOD(a.record_year, 4) = 0)), 1) AS avg_daily_arrivals "
        + "FROM arrival_record a "
        + "JOIN country c ON c.country_id = a.country_id "
        + "JOIN month_ref m ON m.month_no = a.record_month "
        + "WHERE a.record_year >= ? AND a.arrivals > ? "
        + "ORDER BY a.arrivals DESC";

    private static final String SQL_Q6 =
        "SELECT ct.region_name AS continent, "
        + "sr.region_name AS subregion, "
        + "SUM(a.arrivals) AS arrivals, "
        + "ROUND(100 * SUM(a.arrivals) / (SELECT SUM(arrivals) "
        + "FROM arrival_record WHERE record_year = ?), 2) "
        + "AS pct_of_total "
        + "FROM arrival_record a "
        + "JOIN country c ON c.country_id = a.country_id "
        + "JOIN region sr ON sr.region_id = c.region_id "
        + "JOIN region ct ON ct.region_id = sr.parent_region_id "
        + "WHERE a.record_year = ? "
        + "GROUP BY ct.region_id, ct.region_name, "
        + "sr.region_id, sr.region_name "
        + "ORDER BY arrivals DESC";

    private static final String SQL_Q7 =
        "SELECT ct.region_name AS continent, "
        + "sr.region_name AS subregion, "
        + "SUM(y1.arrivals) AS arrivals_base, "
        + "SUM(y2.arrivals) AS arrivals_compare, "
        + "ROUND(100 * (SUM(y2.arrivals) - SUM(y1.arrivals)) "
        + "/ SUM(y1.arrivals), 1) AS pct_change "
        + "FROM arrival_record y1 "
        + "JOIN arrival_record y2 ON y2.country_id = y1.country_id "
        + "AND y2.record_month = y1.record_month "
        + "JOIN country c ON c.country_id = y1.country_id "
        + "JOIN region sr ON sr.region_id = c.region_id "
        + "JOIN region ct ON ct.region_id = sr.parent_region_id "
        + "WHERE y1.record_year = ? AND y2.record_year = ? "
        + "GROUP BY ct.region_id, ct.region_name, "
        + "sr.region_id, sr.region_name "
        + "ORDER BY pct_change DESC";

    private static final String SQL_Q9 =
        "SELECT ct.region_name AS continent, m.monsoon AS season, "
        + "SUM(a.arrivals) AS arrivals, "
        + "ROUND(100 * SUM(a.arrivals) / (SELECT SUM(a2.arrivals) "
        + "FROM arrival_record a2 "
        + "JOIN country c2 ON c2.country_id = a2.country_id "
        + "JOIN region sr2 ON sr2.region_id = c2.region_id "
        + "WHERE a2.record_year = ? "
        + "AND sr2.parent_region_id = ct.region_id), 1) "
        + "AS pct_of_continent "
        + "FROM arrival_record a "
        + "JOIN month_ref m ON m.month_no = a.record_month "
        + "JOIN country c ON c.country_id = a.country_id "
        + "JOIN region sr ON sr.region_id = c.region_id "
        + "JOIN region ct ON ct.region_id = sr.parent_region_id "
        + "WHERE a.record_year = ? "
        + "GROUP BY ct.region_id, ct.region_name, m.monsoon "
        + "ORDER BY ct.region_name, arrivals DESC";

    private static final String SQL_Q2 =
        "SELECT country_id, country_name, "
        + "CONCAT('Island market: ', country_name) AS label "
        + "FROM country WHERE country_name LIKE '%Island%' "
        + "ORDER BY country_name";

    private static final String SQL_Q3 =
        "SELECT month_no, CONCAT('Q', quarter_no, ' (', month_name, ')') "
        + "AS quarter_label, "
        + "CONCAT(month_name, ' has ', days_in_month, ' days') "
        + "AS length_text, monsoon AS monsoon_season "
        + "FROM month_ref ORDER BY month_no";

    private static final String SQL_Q4 =
        "SELECT source_id, coverage_year, months_covered, "
        + "12 - months_covered AS months_missing, "
        + "DATE_FORMAT(CURDATE(), '%Y') - coverage_year AS years_ago, "
        + "DATE_FORMAT(retrieved_date, '%d %b %Y') AS retrieved, "
        + "DATEDIFF(CURDATE(), retrieved_date) AS days_since_retrieval "
        + "FROM data_source ORDER BY coverage_year DESC";

    private static final String SQL_Q5 =
        "SELECT c.country_name, COUNT(*) AS months_reported, "
        + "MIN(a.record_year) AS first_year, "
        + "MAX(a.record_year) AS last_year, "
        + "MAX(a.arrivals) AS busiest_month_arrivals "
        + "FROM country c "
        + "JOIN arrival_record a ON a.country_id = c.country_id "
        + "WHERE c.country_name LIKE 'U%' "
        + "AND (c.country_name LIKE '% %' OR c.country_name LIKE '%-%') "
        + "GROUP BY c.country_id, c.country_name "
        + "ORDER BY months_reported DESC, c.country_name";

    private static final String SQL_Q8 =
        "SELECT c.country_name, sr.region_name AS subregion, "
        + "a.arrivals AS arrivals_dec_2024 "
        + "FROM arrival_record a "
        + "JOIN country c ON c.country_id = a.country_id "
        + "JOIN region sr ON sr.region_id = c.region_id "
        + "WHERE a.record_year = 2024 AND a.record_month = 12 "
        + "AND a.arrivals > (SELECT AVG(a2.arrivals) "
        + "FROM arrival_record a2 "
        + "JOIN country c2 ON c2.country_id = a2.country_id "
        + "WHERE a2.record_year = 2024 AND a2.record_month = 12 "
        + "AND c2.region_id = c.region_id) "
        + "ORDER BY sr.region_name, a.arrivals DESC";

    private static final String SQL_Q10 =
        "SELECT b.bloc_code, b.bloc_type, a.record_year, "
        + "(SELECT COUNT(*) FROM country_bloc cb2 "
        + "WHERE cb2.bloc_id = b.bloc_id) AS member_countries, "
        + "SUM(a.arrivals) AS arrivals, "
        + "ROUND(100 * SUM(a.arrivals) / (SELECT SUM(arrivals) "
        + "FROM arrival_record WHERE record_year = a.record_year), 1) "
        + "AS pct_of_year "
        + "FROM bloc b "
        + "JOIN country_bloc cb ON cb.bloc_id = b.bloc_id "
        + "JOIN arrival_record a ON a.country_id = cb.country_id "
        + "WHERE a.record_year IN (2019, 2024) "
        + "GROUP BY b.bloc_id, b.bloc_code, b.bloc_type, a.record_year "
        + "ORDER BY a.record_year, arrivals DESC";

    // all ten Part 3 queries: title, SQL and the values for the ? marks
    private static final int QUERY_COUNT = 10;
    private static final String[] QUERY_TITLE =
    {
        "Q1 Country-months with more than 50000 arrivals since 2019",
        "Q2 Island markets",
        "Q3 Month labels, seasons and lengths",
        "Q4 Age and completeness of the data sources",
        "Q5 Markets starting with U that have a space or hyphen",
        "Q6 Arrivals per sub-region 2019",
        "Q7 Recovery by sub-region 2019 -> 2024",
        "Q8 Markets above their sub-region average, December 2024",
        "Q9 Seasonality by continent 2024",
        "Q10 Arrivals per bloc in 2019 and 2024"
    };
    private static final String[] QUERY_SQL =
    {
        SQL_Q1, SQL_Q2, SQL_Q3, SQL_Q4, SQL_Q5,
        SQL_Q6, SQL_Q7, SQL_Q8, SQL_Q9, SQL_Q10
    };
    private static final Object[][] QUERY_VALUES =
    {
        {BASE_YEAR, BUSY_MIN_ARRIVALS}, {}, {}, {}, {},
        {BASE_YEAR, BASE_YEAR}, {BASE_YEAR, COMPARE_YEAR}, {},
        {COMPARE_YEAR, COMPARE_YEAR}, {}
    };

    // SQL used by the INSERT / UPDATE / DELETE menu options and the
    // audit check
    private static final String SQL_AUDIT =
        "SELECT audit_id, action_type, record_year, record_month, "
        + "old_value, new_value, changed_at FROM arrival_audit "
        + "WHERE country_id = (SELECT country_id FROM country "
        + "WHERE country_name = ?) ORDER BY audit_id DESC";

    private static final String SQL_INSERT =
        "INSERT INTO arrival_record (country_id, record_year, "
        + "record_month, arrivals, source_id, note) "
        + "SELECT c.country_id, ?, ?, ?, s.source_id, ? "
        + "FROM country c, data_source s "
        + "WHERE c.country_name = ? AND s.coverage_year = ?";

    private static final String SQL_UPDATE =
        "UPDATE arrival_record a "
        + "JOIN country c ON c.country_id = a.country_id "
        + "SET a.arrivals = ? WHERE c.country_name = ? "
        + "AND a.record_year = ? AND a.record_month = ?";

    private static final String SQL_DELETE =
        "DELETE a FROM arrival_record a "
        + "JOIN country c ON c.country_id = a.country_id "
        + "WHERE c.country_name = ? AND a.record_year = ? "
        + "AND a.record_month = ?";

    private static final String SQL_ROW =
        "SELECT c.country_name, a.record_year, a.record_month, "
        + "a.arrivals, a.note FROM arrival_record a "
        + "JOIN country c ON c.country_id = a.country_id "
        + "WHERE c.country_name = ? AND a.record_year = ? "
        + "AND a.record_month = ?";

    // connection options; they can be changed from the command line
    private static String host = "127.0.0.1";
    private static int port = DEFAULT_PORT;
    private static String user = "root";
    private static String database = "Wijethunga_23598151";
    private static boolean load = false;
    private static String dataDir = DEFAULT_DATA_DIR;

    // adds spaces on the right so columns line up
    private static String pad(String text, int width)
    {
        StringBuilder builder = new StringBuilder(text);

        while (builder.length() < width)
        {
            builder.append(' ');
        }

        return builder.toString();
    }

    // reads the current row of a result set as text
    private static String[] readRow(ResultSet rs, int cols)
        throws SQLException
    {
        String[] row = new String[cols];
        String value;

        for (int i = 0; i < cols; i++)
        {
            value = rs.getString(i + FIRST);
            if (value == null)
            {
                row[i] = "NULL";
            }
            else
            {
                row[i] = value;
            }
        }

        return row;
    }

    // prints a result set as a table (first 15 rows only)
    private static void printTable(String title, ResultSet rs)
        throws SQLException
    {
        ResultSetMetaData md = rs.getMetaData();
        int cols = md.getColumnCount();
        String[][] rows = new String[MAX_ROWS][];
        int total = 0;

        System.out.println("\n=== " + title + " ===");
        while (rs.next())
        {
            if (total < MAX_ROWS)
            {
                rows[total] = readRow(rs, cols);
            }
            total++;
        }

        if (total == 0)
        {
            System.out.println("(no rows)");
        }
        else
        {
            printRows(md, rows, Math.min(total, MAX_ROWS));
            if (total > MAX_ROWS)
            {
                System.out.println("... " + (total - MAX_ROWS)
                    + " more rows");
            }
        }
    }

    // prints the column names and the stored rows
    private static void printRows(ResultSetMetaData md, String[][] rows,
        int shown) throws SQLException
    {
        int cols = md.getColumnCount();
        int[] width = new int[cols];
        StringBuilder head = new StringBuilder();
        StringBuilder line;

        for (int i = 0; i < cols; i++)
        {
            width[i] = md.getColumnLabel(i + FIRST).length();
            for (int r = 0; r < shown; r++)
            {
                width[i] = Math.max(width[i], rows[r][i].length());
            }
            head.append(pad(md.getColumnLabel(i + FIRST), width[i]));
            head.append(pad("", COLUMN_GAP));
        }
        System.out.println(head.toString().stripTrailing());
        System.out.println("-".repeat(
            head.toString().stripTrailing().length()));

        for (int r = 0; r < shown; r++)
        {
            line = new StringBuilder();
            for (int i = 0; i < cols; i++)
            {
                line.append(pad(rows[r][i], width[i]));
                line.append(pad("", COLUMN_GAP));
            }
            System.out.println(line.toString().stripTrailing());
        }
    }

    // runs a SELECT with ? values and prints the result
    private static void query(Connection conn, String title, String sql,
        Object... params) throws SQLException
    {
        try (PreparedStatement ps = conn.prepareStatement(sql))
        {
            for (int i = 0; i < params.length; i++)
            {
                ps.setObject(i + FIRST, params[i]);
            }
            try (ResultSet rs = ps.executeQuery())
            {
                printTable(title, rs);
            }
        }
    }

    // calls sp_country_summary (IN parameters); its error is shown,
    // not fatal
    static void callCountrySummary(Connection conn, String country,
        int from, int to)
    {
        try (PreparedStatement ps =
            conn.prepareStatement("CALL sp_country_summary(?, ?, ?)"))
        {
            ps.setString(FIRST, country);
            ps.setInt(SECOND, from);
            ps.setInt(THIRD, to);
            try (ResultSet rs = ps.executeQuery())
            {
                printTable("sp_country_summary('" + country + "', "
                    + from + ", " + to + ")", rs);
            }
        }
        catch (SQLException e)
        {
            System.out.println("\nProcedure refused the request: "
                + e.getMessage());
        }
    }

    // calls sp_top_markets; its OUT parameter is a session variable
    // that is read back with a SELECT on the same connection
    static void callTopMarkets(Connection conn, int year, int n)
        throws SQLException
    {
        try (PreparedStatement ps = conn.prepareStatement(
            "CALL sp_top_markets(?, ?, @year_total)"))
        {
            ps.setInt(FIRST, year);
            ps.setInt(SECOND, n);
            try (ResultSet rs = ps.executeQuery())
            {
                printTable("sp_top_markets(" + year + ", " + n + ")", rs);
            }
        }
        query(conn, "OUT parameter: all arrivals in " + year,
            "SELECT @year_total AS all_markets_total");
    }

    // runs a statement without parameters (used for the transaction
    // commands)
    private static void runSql(Connection conn, String sql)
        throws SQLException
    {
        try (Statement st = conn.createStatement())
        {
            st.executeUpdate(sql);
        }
    }

    // cuts text at every separator character into the array; a separator
    // inside double quotes belongs to the field, and "" is one quote
    private static void splitText(String text, char separator,
        String[] parts)
    {
        int field = 0;
        boolean quoted = false;
        StringBuilder current = new StringBuilder();
        int i;

        for (i = 0; i < parts.length; i++)
        {
            parts[i] = null;
        }
        for (i = 0; i <= text.length(); i++)
        {
            if (i == text.length() || (text.charAt(i) == separator
                && !quoted))
            {
                if (field < parts.length)
                {
                    parts[field] = current.toString();
                }
                field++;
                current.setLength(0);
            }
            else if (text.charAt(i) == '"')
            {
                if (quoted && i + FIRST < text.length()
                    && text.charAt(i + FIRST) == '"')
                {
                    current.append('"');
                    i++;
                }
                else
                {
                    quoted = !quoted;
                }
            }
            else
            {
                current.append(text.charAt(i));
            }
        }
    }

    // adds a leading zero to a one-digit number
    private static String twoDigits(String number)
    {
        String result = number;

        if (number.length() < OPTION_PAIR)
        {
            result = "0" + number;
        }

        return result;
    }

    // changes m/d/yyyy into yyyy-mm-dd (other text stays unchanged)
    private static String isoDate(String text)
    {
        String[] part = new String[DATE_PARTS];
        String iso = text;

        splitText(text, '/', part);
        if (part[OPTION_PAIR] != null)
        {
            iso = part[OPTION_PAIR] + "-" + twoDigits(part[0]) + "-"
                + twoDigits(part[FIRST]);
        }

        return iso;
    }

    // sets one value of a prepared statement according to its type
    private static void bindValue(PreparedStatement ps, int index,
        char type, String value) throws SQLException
    {
        switch (type)
        {
            case 'I':
                ps.setInt(index, Integer.parseInt(value));
                break;
            case 'N':
                if (value == null || value.isEmpty())
                {
                    ps.setNull(index, Types.INTEGER);
                }
                else
                {
                    ps.setInt(index, Integer.parseInt(value));
                }
                break;
            case 'D':
                ps.setString(index, isoDate(value));
                break;
            default:
                ps.setString(index, value);
        }
    }

    // reads one CSV file and inserts its rows; returns the row count
    private static int loadTable(Connection conn, String dir, int table)
        throws IOException, SQLException
    {
        int rows = 0;
        String types = LOAD_TYPES[table];
        String[] fields = new String[types.length()];
        String path = dir + File.separator + LOAD_TABLES[table] + ".csv";
        String line;
        int c;

        try (BufferedReader in = new BufferedReader(new InputStreamReader(
                new FileInputStream(path), "UTF-8"));
            PreparedStatement ps = conn.prepareStatement(LOAD_SQL[table]))
        {
            in.readLine();
            line = in.readLine();
            while (line != null)
            {
                splitText(line, ',', fields);
                for (c = 0; c < fields.length; c++)
                {
                    bindValue(ps, c + FIRST, types.charAt(c), fields[c]);
                }
                ps.addBatch();
                rows++;
                if (rows % BATCH_SIZE == 0)
                {
                    ps.executeBatch();
                }
                line = in.readLine();
            }
            ps.executeBatch();
        }

        return rows;
    }

    // loads all CSV files in one transaction: COMMIT, or ROLLBACK on error
    static void loadAll(Connection conn, String dir) throws SQLException
    {
        int table;
        int rows;

        System.out.println("\n=== Loading the CSV files from " + dir
            + " ===");
        runSql(conn, SQL_START);
        try
        {
            for (table = 0; table < TABLE_COUNT; table++)
            {
                rows = loadTable(conn, dir, table);
                System.out.println(pad(LOAD_TABLES[table], LABEL_WIDTH)
                    + rows + " rows");
            }
            runSql(conn, SQL_COMMIT);
            System.out.println("Load committed.");
        }
        catch (SQLException | IOException | NumberFormatException e)
        {
            runSql(conn, SQL_ROLLBACK);
            System.out.println("Load rolled back: " + e.getMessage());
        }
    }

    // shows a prompt and reads one line (0 = quit at end of input)
    private static String ask(BufferedReader in, String prompt)
        throws IOException
    {
        String answer;
        String line;

        System.out.print(prompt);
        line = in.readLine();
        if (line == null)
        {
            answer = CHOICE_QUIT;
        }
        else
        {
            answer = line.trim();
        }

        return answer;
    }

    // runs one menu choice; returns false when the user quits
    private static boolean handleChoice(Connection conn, BufferedReader in,
        String choice) throws IOException, SQLException
    {
        boolean keepGoing = true;

        switch (choice)
        {
            case CHOICE_SUMMARY:
                askCountrySummary(conn, in);
                break;
            case CHOICE_TOP:
                askTopMarkets(conn, in);
                break;
            case CHOICE_INSERT:
                askInsert(conn, in);
                break;
            case CHOICE_UPDATE:
                askUpdate(conn, in);
                break;
            case CHOICE_DELETE:
                askDelete(conn, in);
                break;
            case CHOICE_ONE_QUERY:
                askQuery(conn, in);
                break;
            case CHOICE_ALL_QUERIES:
                runAllQueries(conn);
                break;
            case CHOICE_LOAD:
                loadAll(conn, dataDir);
                break;
            case CHOICE_QUIT:
                keepGoing = false;
                break;
            default:
                System.out.println("Unknown option");
        }

        return keepGoing;
    }

    // asks for a country and two years, then calls the procedure
    private static void askCountrySummary(Connection conn,
        BufferedReader in) throws IOException
    {
        String country = ask(in, "Country name (e.g. India): ");
        int from = Integer.parseInt(ask(in, "From year: "));
        int to = Integer.parseInt(ask(in, "To year: "));

        callCountrySummary(conn, country, from, to);
    }

    // asks for a year and a number, then calls the procedure
    private static void askTopMarkets(Connection conn, BufferedReader in)
        throws IOException, SQLException
    {
        int year = Integer.parseInt(ask(in, "Year: "));
        int count = Integer.parseInt(ask(in, "How many: "));

        callTopMarkets(conn, year, count);
    }

    // runs Part 3 query number 1 - 10
    static void runQuery(Connection conn, int number) throws SQLException
    {
        query(conn, QUERY_TITLE[number - FIRST],
            QUERY_SQL[number - FIRST], QUERY_VALUES[number - FIRST]);
    }

    // runs all ten Part 3 queries one after the other
    static void runAllQueries(Connection conn) throws SQLException
    {
        int number;

        for (number = FIRST; number <= QUERY_COUNT; number++)
        {
            runQuery(conn, number);
        }
    }

    // shows the ten queries with a short description of each
    private static void listQueries()
    {
        int number;

        System.out.println();
        for (number = FIRST; number <= QUERY_COUNT; number++)
        {
            System.out.println(" " + QUERY_TITLE[number - FIRST]);
        }
    }

    // shows the list of queries, then asks which one to run
    private static void askQuery(Connection conn, BufferedReader in)
        throws IOException, SQLException
    {
        int number;

        listQueries();
        number = Integer.parseInt(ask(in, "Query number (1 - "
            + QUERY_COUNT + "): "));

        if (number >= FIRST && number <= QUERY_COUNT)
        {
            runQuery(conn, number);
        }
        else
        {
            System.out.println("There is no query " + number);
        }
    }

    // runs one INSERT / UPDATE / DELETE in a transaction; COMMIT, or
    // ROLLBACK and the error text when MySQL or a trigger refuses it
    private static void runChange(Connection conn, String label,
        String sql, Object... params) throws SQLException
    {
        int rows;

        runSql(conn, SQL_START);
        try (PreparedStatement ps = conn.prepareStatement(sql))
        {
            for (int i = 0; i < params.length; i++)
            {
                ps.setObject(i + FIRST, params[i]);
            }
            rows = ps.executeUpdate();
            runSql(conn, SQL_COMMIT);
            System.out.println(label + " -> " + rows + " row(s) changed");
            if (rows == 0)
            {
                System.out.println("Nothing matched: check the country"
                    + " name, year and month.");
            }
        }
        catch (SQLException e)
        {
            runSql(conn, SQL_ROLLBACK);
            System.out.println(label + " refused, rolled back: "
                + e.getMessage());
        }
    }

    // asks for a new arrival record and INSERTs it
    private static void askInsert(Connection conn, BufferedReader in)
        throws IOException, SQLException
    {
        String country = ask(in, "Country name: ");
        int year = Integer.parseInt(ask(in, "Year: "));
        int month = Integer.parseInt(ask(in, "Month (1 - 12): "));
        int arrivals = Integer.parseInt(ask(in, "Arrivals: "));

        runChange(conn, "INSERT", SQL_INSERT, year, month, arrivals,
            "inserted from the Main.java menu", country, year);
        query(conn, "The record", SQL_ROW, country, year, month);
    }

    // asks which record to change and UPDATEs its arrivals
    private static void askUpdate(Connection conn, BufferedReader in)
        throws IOException, SQLException
    {
        String country = ask(in, "Country name: ");
        int year = Integer.parseInt(ask(in, "Year: "));
        int month = Integer.parseInt(ask(in, "Month (1 - 12): "));
        int arrivals = Integer.parseInt(ask(in, "New arrivals: "));

        runChange(conn, "UPDATE", SQL_UPDATE, arrivals, country, year,
            month);
        query(conn, "The record", SQL_ROW, country, year, month);
        query(conn, "arrival_audit rows written by the triggers for "
            + country, SQL_AUDIT, country);
    }

    // asks which record to remove and DELETEs it
    private static void askDelete(Connection conn, BufferedReader in)
        throws IOException, SQLException
    {
        String country = ask(in, "Country name: ");
        int year = Integer.parseInt(ask(in, "Year: "));
        int month = Integer.parseInt(ask(in, "Month (1 - 12): "));

        runChange(conn, "DELETE", SQL_DELETE, country, year, month);
        query(conn, "arrival_audit rows written by the triggers for "
            + country, SQL_AUDIT, country);
    }

    // shows the menu again and again until the user quits
    static void menu(Connection conn) throws IOException, SQLException
    {
        BufferedReader in =
            new BufferedReader(new InputStreamReader(System.in));
        boolean running = true;

        while (running)
        {
            System.out.println(MENU);
            try
            {
                running = handleChoice(conn, in, ask(in, "Choose: "));
            }
            catch (NumberFormatException e)
            {
                System.out.println("Please enter a whole number.");
            }
        }
    }

    // reads the command-line options; false if one is wrong
    private static boolean parseOptions(String[] args)
    {
        boolean valid = true;
        int i = 0;

        while (valid && i < args.length)
        {
            if (args[i].equals("--load"))
            {
                load = true;
                i++;
            }
            else if (i + FIRST < args.length)
            {
                valid = applyOption(args[i], args[i + FIRST]);
                i += OPTION_PAIR;
            }
            else
            {
                valid = false;
            }
        }
        if (!valid)
        {
            System.err.println("Bad option. Use: --host H --port P"
                + " --user U --database D --data DIR --load");
        }

        return valid;
    }

    // stores one option that has a value
    private static boolean applyOption(String name, String value)
    {
        boolean known = true;

        switch (name)
        {
            case "--host":
                host = value;
                break;
            case "--port":
                try
                {
                    port = Integer.parseInt(value);
                }
                catch (NumberFormatException e)
                {
                    known = false;
                }
                break;
            case "--user":
                user = value;
                break;
            case "--database":
                database = value;
                break;
            case "--data":
                dataDir = value;
                break;
            default:
                known = false;
        }

        return known;
    }

    // password from TOURISM_DB_PASSWORD or typed on the console (hidden)
    private static String readPassword()
    {
        String password = System.getenv("TOURISM_DB_PASSWORD");
        Console console;

        if (password == null)
        {
            console = System.console();
            if (console == null)
            {
                System.err.println("No console available: "
                    + "set TOURISM_DB_PASSWORD");
            }
            else
            {
                password = new String(console.readPassword(
                    "MySQL password for " + user + ": "));
            }
        }

        return password;
    }

    // opens the connection, loads the data or shows the menu
    private static int connectAndRun(String password)
    {
        int status = 0;
        String url = "jdbc:mysql://" + host + ":" + port + "/" + database
            + "?useUnicode=true&characterEncoding=UTF-8&useSSL=false"
            + "&allowPublicKeyRetrieval=true";

        try (Connection conn =
            DriverManager.getConnection(url, user, password))
        {
            System.out.println("Connected to MySQL "
                + conn.getMetaData().getDatabaseProductVersion()
                + " - database " + database);
            if (load)
            {
                loadAll(conn, dataDir);
            }
            if (!load)
            {
                menu(conn);
            }
        }
        catch (SQLException | IOException e)
        {
            System.err.println("Database error: " + e.getMessage());
            status = EXIT_DB_ERROR;
        }

        return status;
    }

    // starts the program
    public static void main(String[] args)
        throws UnsupportedEncodingException
    {
        int status = EXIT_USAGE;
        String password;

        System.setOut(new PrintStream(System.out, true, "UTF-8"));
        if (parseOptions(args))
        {
            password = readPassword();
            if (password != null)
            {
                status = connectAndRun(password);
            }
        }

        if (status == 0)
        {
            System.out.println("\nConnection closed.");
        }
        else
        {
            System.exit(status);
        }
    }
}
