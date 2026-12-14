package com.sims.util;

import java.sql.Connection;
import java.sql.SQLException;

import com.mysql.cj.jdbc.MysqlDataSource;
import com.sims.config.DatabaseConfig;

/**
 * Provides JDBC connections for application data access.
 * Each caller is responsible for closing its connection.
 */
public final class DatabaseConnection {

    private DatabaseConnection() {
    }

    /**
     * Opens a new database connection using the application account.
     *
     * @return an active JDBC connection
     * @throws SQLException if the connection cannot be established
     */
    public static Connection getConnection() throws SQLException {

        MysqlDataSource dataSource = new MysqlDataSource();

        dataSource.setURL(DatabaseConfig.getUrl());

        return dataSource.getConnection(
                DatabaseConfig.getUsername(),
                DatabaseConfig.getPassword());
    }
}
