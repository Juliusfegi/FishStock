:- module(fishstock_accounts, [
    initialize_staff_users/0,
    staff_user_exists/1,
    authenticate_staff/2,
    list_staff_users/1,
    add_staff_user/3,
    update_staff_password/2,
    remove_staff_user/1
]).

:- use_module(library(crypto)).
:- use_module(library(http/json)).
:- use_module(library(lists)).
:- use_module(library(pairs)).
:- dynamic managed_user/3.

initialize_staff_users :-
    staff_users_file(File),
    (   exists_file(File)
    ->  load_staff_users(File)
    ;   save_staff_users
    ).

staff_user_exists(Username) :-
    managed_user(Username, _, _).

authenticate_staff(Username, Password) :-
    managed_user(Username, PasswordHash, _),
    crypto_password_hash(Password, PasswordHash).

list_staff_users(Users) :-
    findall(CreatedAt-_{username: Username, role: user, created_at: CreatedAt},
            managed_user(Username, _, CreatedAt),
            Pairs),
    keysort(Pairs, Sorted),
    pairs_values(Sorted, Users).

add_staff_user(Username, Password, CreatedAt) :-
    valid_username(Username),
    valid_password(Password),
    \+ managed_user(Username, _, _),
    crypto_password_hash(Password, PasswordHash),
    get_time(CreatedAt),
    assertz(managed_user(Username, PasswordHash, CreatedAt)),
    save_staff_users.

update_staff_password(Username, Password) :-
    valid_password(Password),
    retract(managed_user(Username, _, CreatedAt)),
    crypto_password_hash(Password, PasswordHash),
    assertz(managed_user(Username, PasswordHash, CreatedAt)),
    save_staff_users.

remove_staff_user(Username) :-
    atom(Username),
    retract(managed_user(Username, _, _)),
    save_staff_users.

valid_username(Username) :-
    atom(Username),
    atom_length(Username, Length),
    Length >= 3,
    atom_chars(Username, Characters),
    maplist(valid_username_character, Characters).

valid_username_character(Character) :-
    char_type(Character, alnum),
    !.
valid_username_character('_') :- !.
valid_username_character('-') :- !.
valid_username_character('.').

valid_password(Password) :-
    atom(Password),
    atom_length(Password, Length),
    Length >= 8.

load_staff_users(File) :-
    setup_call_cleanup(
        open(File, read, Stream),
        json_read_dict(Stream, Users),
        close(Stream)
    ),
    is_list(Users),
    retractall(managed_user(_, _, _)),
    maplist(load_staff_user, Users).

load_staff_user(Dict) :-
    get_dict(username, Dict, Username0),
    get_dict(password_hash, Dict, PasswordHash0),
    get_dict(created_at, Dict, CreatedAt),
    text_atom(Username0, Username),
    text_atom(PasswordHash0, PasswordHash),
    valid_username(Username),
    atom(PasswordHash),
    number(CreatedAt),
    assertz(managed_user(Username, PasswordHash, CreatedAt)).

save_staff_users :-
    findall(CreatedAt-_{username: Username, password_hash: PasswordHash,
                        created_at: CreatedAt},
            managed_user(Username, PasswordHash, CreatedAt),
            Pairs),
    keysort(Pairs, Sorted),
    pairs_values(Sorted, Users),
    staff_users_file(File),
    setup_call_cleanup(
        open(File, write, Stream),
        json_write_dict(Stream, Users, [width(0)]),
        close(Stream)
    ).

staff_users_file(File) :-
    source_file(initialize_staff_users, Source),
    file_directory_name(Source, Directory),
    directory_file_path(Directory, 'staff_users.json', File).

text_atom(Value, Atom) :-
    (   string(Value)
    ->  atom_string(Atom, Value)
    ;   atom(Value)
    ->  Atom = Value
    ).
