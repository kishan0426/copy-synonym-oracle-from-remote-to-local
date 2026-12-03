
SET SERVEROUTPUT ON SIZE UNLIMITED;

DECLARE
    ------------------------------------------------
    -- CHANGE ONLY THIS VALUE
    ------------------------------------------------
    v_dblink       VARCHAR2(128) := 'dblink';

    v_sql          VARCHAR2(4000);
    v_cursor       SYS_REFCURSOR;

    v_owner        VARCHAR2(128);
    v_synonym_name VARCHAR2(128);
    v_table_owner  VARCHAR2(128);
    v_table_name   VARCHAR2(128);
    v_db_link      VARCHAR2(128);

    v_created      NUMBER := 0;
    v_skipped      NUMBER := 0;
    v_errors       NUMBER := 0;

BEGIN
    ------------------------------------------------
    -- Validate database link
    ------------------------------------------------
    IF TRIM(v_dblink) IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20001, 'Database link name cannot be empty'
        );
    END IF;

    v_dblink := DBMS_ASSERT.SIMPLE_SQL_NAME(
        TRIM(v_dblink)
    );

    DBMS_OUTPUT.PUT_LINE('================================');
    DBMS_OUTPUT.PUT_LINE('SYNONYM MIGRATION STARTED');
    DBMS_OUTPUT.PUT_LINE('SOURCE DB LINK: ' || v_dblink);
    DBMS_OUTPUT.PUT_LINE('================================');

    ------------------------------------------------
    -- PRIVATE SYNONYMS
    ------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('Copying PRIVATE synonyms...');

    v_sql :=
        'SELECT owner, synonym_name, table_owner, ' ||
        'table_name, db_link ' ||
        'FROM all_synonyms@' || v_dblink ||
        ' WHERE owner <> ''PUBLIC''';

    OPEN v_cursor FOR v_sql;

    LOOP
        FETCH v_cursor INTO
            v_owner,
            v_synonym_name,
            v_table_owner,
            v_table_name,
            v_db_link;

        EXIT WHEN v_cursor%NOTFOUND;

        BEGIN
            v_sql :=
                'CREATE SYNONYM "' ||
                REPLACE(v_owner, '"', '""') || '"."' ||
                REPLACE(v_synonym_name, '"', '""') ||
                '" FOR "' ||
                REPLACE(v_table_owner, '"', '""') ||
                '"."' ||
                REPLACE(v_table_name, '"', '""') || '"';

            IF v_db_link IS NOT NULL THEN
                v_sql := v_sql || '@' ||
                    DBMS_ASSERT.SIMPLE_SQL_NAME(v_db_link);
            END IF;

            EXECUTE IMMEDIATE v_sql;

            v_created := v_created + 1;

            DBMS_OUTPUT.PUT_LINE(
                'CREATED PRIVATE: ' ||
                v_owner || '.' || v_synonym_name
            );

        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = -955 THEN
                    v_skipped := v_skipped + 1;

                    DBMS_OUTPUT.PUT_LINE(
                        'SKIPPED PRIVATE: ' ||
                        v_owner || '.' || v_synonym_name
                    );
                ELSE
                    v_errors := v_errors + 1;

                    DBMS_OUTPUT.PUT_LINE(
                        'ERROR PRIVATE: ' ||
                        v_owner || '.' || v_synonym_name ||
                        ' - ' || SQLERRM
                    );
                END IF;
        END;
    END LOOP;

    CLOSE v_cursor;

    ------------------------------------------------
    -- PUBLIC SYNONYMS
    ------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('Copying PUBLIC synonyms...');

    v_sql :=
        'SELECT owner, synonym_name, table_owner, ' ||
        'table_name, db_link ' ||
        'FROM all_synonyms@' || v_dblink ||
        ' WHERE owner = ''PUBLIC''';

    OPEN v_cursor FOR v_sql;

    LOOP
        FETCH v_cursor INTO
            v_owner,
            v_synonym_name,
            v_table_owner,
            v_table_name,
            v_db_link;

        EXIT WHEN v_cursor%NOTFOUND;

        BEGIN
            v_sql :=
                'CREATE PUBLIC SYNONYM "' ||
                REPLACE(v_synonym_name, '"', '""') ||
                '" FOR "' ||
                REPLACE(v_table_owner, '"', '""') ||
                '"."' ||
                REPLACE(v_table_name, '"', '""') || '"';

            IF v_db_link IS NOT NULL THEN
                v_sql := v_sql || '@' ||
                    DBMS_ASSERT.SIMPLE_SQL_NAME(v_db_link);
            END IF;

            EXECUTE IMMEDIATE v_sql;

            v_created := v_created + 1;

            DBMS_OUTPUT.PUT_LINE(
                'CREATED PUBLIC: ' || v_synonym_name
            );

        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = -955 THEN
                    v_skipped := v_skipped + 1;

                    DBMS_OUTPUT.PUT_LINE(
                        'SKIPPED PUBLIC: ' || v_synonym_name
                    );
                ELSE
                    v_errors := v_errors + 1;

                    DBMS_OUTPUT.PUT_LINE(
                        'ERROR PUBLIC: ' || v_synonym_name ||
                        ' - ' || SQLERRM
                    );
                END IF;
        END;
    END LOOP;

    CLOSE v_cursor;

    ------------------------------------------------
    -- SUMMARY
    ------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(CHR(10));
    DBMS_OUTPUT.PUT_LINE('================================');
    DBMS_OUTPUT.PUT_LINE('MIGRATION COMPLETED');
    DBMS_OUTPUT.PUT_LINE('================================');
    DBMS_OUTPUT.PUT_LINE('Created : ' || v_created);
    DBMS_OUTPUT.PUT_LINE('Skipped : ' || v_skipped);
    DBMS_OUTPUT.PUT_LINE('Errors  : ' || v_errors);
    DBMS_OUTPUT.PUT_LINE('================================');

EXCEPTION
    WHEN OTHERS THEN
        IF v_cursor%ISOPEN THEN
            CLOSE v_cursor;
        END IF;

        DBMS_OUTPUT.PUT_LINE('FATAL ERROR: ' || SQLERRM);
        RAISE;
END;
/
