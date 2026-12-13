# PostgreSQL client with readable output; no predefined database or credentials.
# Supply normal psql arguments, e.g. sql -d DATABASE -f query.sql.
sql() {
    emulate -L zsh
    command psql -X -P linestyle=unicode -P null=NULL "$@"
}
if (( $+functions[compdef] )); then
    if (( $+functions[_zsh_extensions] )); then
        compdef _zsh_extensions sql
    else
        # PostgreSQL completion can connect to a database just to complete a word.
        _zsh_sql_complete() {
            _message 'Enter SQL arguments manually'
        }
        compdef _zsh_sql_complete sql
    fi
fi
