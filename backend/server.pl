:- use_module(library(http/thread_httpd)).
:- use_module(library(http/http_dispatch)).
:- use_module(library(http/http_json)).
:- use_module(library(http/http_files)).
:- use_module(library(http/http_error)).
:- use_module(library(http/http_session)).
:- use_module(library(http/json)).
:- use_module(library(pairs)).
:- use_module(accounts).
:- use_module(main).

:- dynamic account/3.

:- http_set_session_options([http_only(true), samesite(strict), timeout(1800)]).

:- http_handler(root(api/me), me_handler, []).
:- http_handler(root(api/login), login_handler, []).
:- http_handler(root(api/logout), logout_handler, []).
:- http_handler(root(api/products), products_handler, []).
:- http_handler(root(api/products/delete), delete_product_handler, []).
:- http_handler(root(api/stock), stock_handler, []).
:- http_handler(root(api/'stock-movements'), stock_movements_handler, []).
:- http_handler(root(api/suppliers), suppliers_handler, []).
:- http_handler(root(api/suppliers/delete), delete_supplier_handler, []).
:- http_handler(root(api/users), users_handler, []).
:- http_handler(root(api/users/delete), delete_user_handler, []).
:- http_handler(root(api/replenishments), replenishments_handler, []).
:- http_handler(root(api/replenishments/approve), approve_replenishment_handler, []).
:- http_handler(root(api/reports), reports_handler, []).
:- http_handler(root('style.css'), style_handler, []).
:- http_handler(root('app.js'), script_handler, []).
:- http_handler(root(.), home_handler, []).

home_handler(Request) :-
    frontend_file('index.html', HtmlFile),
    http_reply_file(HtmlFile, [unsafe(true)], Request).

style_handler(Request) :-
    frontend_file('style.css', File),
    http_reply_file(File, [unsafe(true)], Request).

script_handler(Request) :-
    frontend_file('app.js', File),
    http_reply_file(File, [unsafe(true)], Request).

frontend_file(Name, File) :-
    source_file(home_handler(_), Source),
    file_directory_name(Source, Directory),
    directory_file_path(Directory, '../frontend', FrontendDirectory),
    directory_file_path(FrontendDirectory, Name, AssetPath),
    absolute_file_name(AssetPath, File, [access(read), file_type(regular)]).

products_handler(Request) :-
    (   memberchk(method(get), Request)
    ->  (   require_login
        ->  findall(Name-Product,
                    (product_dict(Product), get_dict(name, Product, Name)),
                    ProductPairs),
            keysort(ProductPairs, SortedPairs),
            pairs_values(SortedPairs, Products),
            reply_json_dict(_{products: Products})
        ;   true
        )
    ;   memberchk(method(post), Request)
    ->  (   require_admin
        ->  http_read_json_dict(Request, Input),
            create_product_response(Input)
        ;   true
        )
    ;   memberchk(method(put), Request)
    ->  (   require_admin
        ->  http_read_json_dict(Request, Input),
            update_product_response(Input)
        ;   true
        )
    ;   throw(http_reply(method_not_allowed(get)))
    ).

me_handler(Request) :-
    (   memberchk(method(get), Request)
    ->  request_role(Role),
        (   Role == anonymous
        ->  reply_json_dict(_{authenticated: false})
        ;   request_user(Username),
            \+ active_account(Role, Username)
        ->  http_session_retractall(role(_)),
            http_session_retractall(username(_)),
            reply_json_dict(_{authenticated: false})
        ;   request_user(Username),
            reply_json_dict(_{authenticated: true, role: Role, username: Username})
        )
    ;   throw(http_reply(method_not_allowed(get)))
    ).

login_handler(Request) :-
    (   memberchk(method(post), Request)
    ->  http_read_json_dict(Request, Input),
        (   get_dict(username, Input, UsernameValue),
            get_dict(password, Input, PasswordValue),
            text_atom(UsernameValue, Username),
            text_atom(PasswordValue, Password),
            matching_role(Username, Password, Role)
        ->  http_open_session(_, [renew(true)]),
            http_session_retractall(role(_)),
            http_session_assert(role(Role)),
            http_session_retractall(username(_)),
            http_session_assert(username(Username)),
            reply_json_dict(_{authenticated: true, role: Role, username: Username})
        ;   reply_json_dict(_{error: "Username or password is incorrect"}, [status(401)])
        )
    ;   throw(http_reply(method_not_allowed(post)))
    ).

logout_handler(Request) :-
    (   memberchk(method(post), Request)
    ->  (   http_in_session(SessionId)
        ->  http_close_session(SessionId)
        ;   true
        ),
        reply_json_dict(_{message: "Logged out"})
    ;   throw(http_reply(method_not_allowed(post)))
    ).

request_role(Role) :-
    (   http_session_data(role(StoredRole))
    ->  Role = StoredRole
    ;   Role = anonymous
    ).

request_user(Username) :-
    (   http_session_data(username(StoredUsername))
    ->  Username = StoredUsername
    ;   Username = anonymous
    ).

require_login :-
    request_role(Role),
    request_user(Username),
    (   memberchk(Role, [admin, user])
    ,   active_account(Role, Username)
    ->  true
    ;   reply_json_dict(_{error: "Please log in to continue"}, [status(401)]),
        fail
    ).

require_admin :-
    request_role(Role),
    (   Role == admin
    ->  require_login
    ;   Role == anonymous
    ->  reply_json_dict(_{error: "Administrator login required"}, [status(401)]),
        fail
    ;   reply_json_dict(_{error: "Administrator access is required"}, [status(403)]),
        fail
    ).

active_account(Role, Username) :-
    (   account(Role, Username, _)
    ;   Role == user,
        staff_user_exists(Username)
    ).

create_product_response(Input) :-
    (   product_fields(Input, Id, Name, Category, Stock, ReorderPoint,
                       TargetStock, Unit, Supplier),
        supplier(Supplier, _, _, _),
        add_product(Id, Name, Category, Stock, ReorderPoint, TargetStock, Unit, Supplier)
    ->  reply_json_dict(_{message: "Product added", id: Id}, [status(201)])
    ;   reply_json_dict(
            _{error: "Invalid product details or product ID already exists"},
            [status(400)]
        )
    ).

update_product_response(Input) :-
    (   product_fields(Input, Id, Name, Category, Stock, ReorderPoint,
                       TargetStock, Unit, Supplier),
        supplier(Supplier, _, _, _),
        product(Id, _, _, PreviousStock, _, _, _, _),
        update_product(Id, Name, Category, Stock, ReorderPoint, TargetStock, Unit, Supplier),
        (   PreviousStock =:= Stock
        ->  true
        ;   request_user(Actor),
            record_stock_adjustment_event(Id, Name, Unit, PreviousStock, Stock,
                                          Actor, _)
        )
    ->  reply_json_dict(_{message: "Product updated", id: Id})
    ;   reply_json_dict(
            _{error: "Product not found or product details are invalid"},
            [status(400)]
        )
    ).

delete_product_handler(Request) :-
    (   memberchk(method(post), Request)
    ->  (   require_admin
        ->  http_read_json_dict(Request, Input),
            (   get_dict(id, Input, IdValue),
                text_atom(IdValue, Id),
                delete_product(Id)
            ->  reply_json_dict(_{message: "Product deleted", id: Id})
            ;   reply_json_dict(_{error: "Product not found"}, [status(404)])
            )
        ;   true
        )
    ;   throw(http_reply(method_not_allowed(post)))
    ).

product_fields(Input, Id, Name, Category, Stock, ReorderPoint,
               TargetStock, Unit, Supplier) :-
    get_dict(id, Input, IdValue),
    get_dict(name, Input, NameValue),
    get_dict(category, Input, CategoryValue),
    get_dict(stock, Input, Stock),
    get_dict(reorder_point, Input, ReorderPoint),
    get_dict(target_stock, Input, TargetStock),
    get_dict(unit, Input, UnitValue),
    get_dict(supplier, Input, SupplierValue),
    text_atom(IdValue, Id),
    text_atom(NameValue, Name),
    text_atom(CategoryValue, Category),
    text_atom(UnitValue, Unit),
    text_atom(SupplierValue, Supplier).

product_dict(_{
    id: Id,
    name: Name,
    category: Category,
    stock: Stock,
    reorder_point: ReorderPoint,
    target_stock: TargetStock,
    unit: Unit,
    supplier: Supplier,
    status: Status,
    status_label: StatusLabel,
    recommended_order: RecommendedOrder
}) :-
    product(Id, Name, Category, Stock, ReorderPoint, TargetStock, Unit, Supplier),
    product_status(Stock, ReorderPoint, Status),
    status_label(Status, StatusLabel),
    (   replenishment_recommendation(Id, _, _, _, _, _, _, _, _, Quantity)
    ->  RecommendedOrder = Quantity
    ;   RecommendedOrder = 0
    ).

status_label(in_stock, "In stock").
status_label(low_stock, "Low stock").
status_label(out_of_stock, "Out of stock").

stock_handler(Request) :-
    (   memberchk(method(post), Request)
    ->  (   require_admin
        ->  http_read_json_dict(Request, Input),
            (   get_dict(id, Input, IdValue),
                get_dict(stock, Input, Stock),
                text_atom(IdValue, Id),
                integer(Stock),
                request_user(Actor),
                record_stock_adjustment(Id, Stock, Actor, Result)
            ->  reply_json_dict(_{message: "Stock updated", id: Id, stock: Stock,
                                  change: Result})
            ;   reply_json_dict(
                    _{error: "Provide a valid product id and a non-negative integer stock value"},
                    [status(400)]
                )
            )
        ;   true
        )
    ;   throw(http_reply(method_not_allowed(post)))
    ).

stock_movements_handler(Request) :-
    (   memberchk(method(get), Request)
    ->  (   require_login
        ->  all_stock_movements(Movements),
            reply_json_dict(_{movements: Movements})
        ;   true
        )
    ;   memberchk(method(post), Request)
    ->  (   require_login
        ->  http_read_json_dict(Request, Input),
            (   get_dict(product_id, Input, ProductIdValue),
                get_dict(type, Input, TypeValue),
                get_dict(quantity, Input, Quantity),
                optional_json_atom(Input, reason, Reason),
                text_atom(ProductIdValue, ProductId),
                text_atom(TypeValue, Type),
                request_user(Actor),
                record_stock_movement(ProductId, Type, Quantity, Reason, Actor, Movement)
            ->  reply_json_dict(_{message: "Stock movement recorded", movement: Movement},
                                [status(201)])
            ;   reply_json_dict(
                    _{error: "Invalid movement. Quantity must be positive, and stock-out cannot exceed available stock."},
                    [status(400)]
                )
            )
        ;   true
        )
    ;   throw(http_reply(method_not_allowed(get)))
    ).

suppliers_handler(Request) :-
    (   memberchk(method(get), Request)
    ->  (   require_admin
        ->  all_suppliers(Suppliers),
            reply_json_dict(_{suppliers: Suppliers})
        ;   true
        )
    ;   memberchk(method(post), Request)
    ->  (   require_admin
        ->  http_read_json_dict(Request, Input),
            (   supplier_fields(Input, Name, ContactName, Email, Phone),
                add_supplier(Name, ContactName, Email, Phone)
            ->  reply_json_dict(_{message: "Supplier added", name: Name}, [status(201)])
            ;   reply_json_dict(_{error: "Supplier details are invalid or the supplier already exists"},
                                [status(400)])
            )
        ;   true
        )
    ;   memberchk(method(put), Request)
    ->  (   require_admin
        ->  http_read_json_dict(Request, Input),
            (   supplier_fields(Input, Name, ContactName, Email, Phone),
                update_supplier(Name, ContactName, Email, Phone)
            ->  reply_json_dict(_{message: "Supplier updated", name: Name})
            ;   reply_json_dict(_{error: "Supplier not found or details are invalid"},
                                [status(400)])
            )
        ;   true
        )
    ;   throw(http_reply(method_not_allowed(get)))
    ).

delete_supplier_handler(Request) :-
    (   memberchk(method(post), Request)
    ->  (   require_admin
        ->  http_read_json_dict(Request, Input),
            (   get_dict(name, Input, NameValue),
                text_atom(NameValue, Name),
                delete_supplier(Name)
            ->  reply_json_dict(_{message: "Supplier deleted", name: Name})
            ;   reply_json_dict(
                    _{error: "Supplier is in use by a product or could not be found"},
                    [status(409)]
                )
            )
        ;   true
        )
    ;   throw(http_reply(method_not_allowed(post)))
    ).

users_handler(Request) :-
    (   memberchk(method(get), Request)
    ->  (   require_admin
        ->  list_staff_users(ManagedUsers),
            findall(_{username: Username, role: user, managed: false},
                    account(user, Username, _),
                    EnvironmentUsers),
            append(EnvironmentUsers, ManagedUsers, Users),
            reply_json_dict(_{users: Users})
        ;   true
        )
    ;   memberchk(method(post), Request)
    ->  (   require_admin
        ->  http_read_json_dict(Request, Input),
            (   get_dict(username, Input, UsernameValue),
                get_dict(password, Input, PasswordValue),
                text_atom(UsernameValue, Username),
                text_atom(PasswordValue, Password),
                \+ account(_, Username, _),
                add_staff_user(Username, Password, CreatedAt)
            ->  reply_json_dict(_{message: "Staff account created",
                                  user: _{username: Username, role: user,
                                          managed: true, created_at: CreatedAt}},
                                [status(201)])
            ;   reply_json_dict(
                    _{error: "Username must be unique and valid; password must be at least 8 characters"},
                    [status(400)]
                )
            )
        ;   true
        )
    ;   memberchk(method(put), Request)
    ->  (   require_admin
        ->  http_read_json_dict(Request, Input),
            (   get_dict(username, Input, UsernameValue),
                get_dict(password, Input, PasswordValue),
                text_atom(UsernameValue, Username),
                text_atom(PasswordValue, Password),
                update_staff_password(Username, Password)
            ->  reply_json_dict(_{message: "Staff password updated", username: Username})
            ;   reply_json_dict(
                    _{error: "Managed staff account not found or password is too short"},
                    [status(400)]
                )
            )
        ;   true
        )
    ;   throw(http_reply(method_not_allowed(get)))
    ).

delete_user_handler(Request) :-
    (   memberchk(method(post), Request)
    ->  (   require_admin
        ->  http_read_json_dict(Request, Input),
            (   get_dict(username, Input, UsernameValue),
                text_atom(UsernameValue, Username),
                remove_staff_user(Username)
            ->  reply_json_dict(_{message: "Staff account removed", username: Username})
            ;   reply_json_dict(
                    _{error: "Managed staff account not found; environment accounts cannot be removed here"},
                    [status(404)]
                )
            )
        ;   true
        )
    ;   throw(http_reply(method_not_allowed(post)))
    ).

replenishments_handler(Request) :-
    (   memberchk(method(get), Request)
    ->  (   require_admin
        ->  all_replenishment_orders(Orders),
            findall(Product,
                    ( product_dict(Product),
                      get_dict(recommended_order, Product, Quantity),
                      Quantity > 0
                    ),
                    Recommendations),
            reply_json_dict(_{orders: Orders, recommendations: Recommendations})
        ;   true
        )
    ;   throw(http_reply(method_not_allowed(get)))
    ).

approve_replenishment_handler(Request) :-
    (   memberchk(method(post), Request)
    ->  (   require_admin
        ->  http_read_json_dict(Request, Input),
            (   get_dict(product_id, Input, ProductIdValue),
                get_dict(quantity, Input, Quantity),
                text_atom(ProductIdValue, ProductId),
                request_user(Actor),
                create_approved_replenishment(ProductId, Quantity, Actor, Order)
            ->  reply_json_dict(_{message: "Replenishment approved", order: Order},
                                [status(201)])
            ;   reply_json_dict(
                    _{error: "Recommendation is no longer current, invalid, or already approved"},
                    [status(400)]
                )
            )
        ;   true
        )
    ;   throw(http_reply(method_not_allowed(post)))
    ).

reports_handler(Request) :-
    (   memberchk(method(get), Request)
    ->  (   require_admin
        ->  findall(Product, product_dict(Product), Products),
            all_stock_movements(Movements),
            all_replenishment_orders(Orders),
            length(Products, ProductCount),
            length(Movements, MovementCount),
            length(Orders, OrderCount),
            get_time(GeneratedAt),
            reply_json_dict(_{
                products: Products,
                movements: Movements,
                replenishments: Orders,
                generated_at: GeneratedAt,
                totals: _{products: ProductCount, movements: MovementCount,
                          approved_orders: OrderCount}
            })
        ;   true
        )
    ;   throw(http_reply(method_not_allowed(get)))
    ).

supplier_fields(Input, Name, ContactName, Email, Phone) :-
    get_dict(name, Input, NameValue),
    get_dict(contact_name, Input, ContactValue),
    get_dict(email, Input, EmailValue),
    get_dict(phone, Input, PhoneValue),
    text_atom(NameValue, Name),
    text_atom(ContactValue, ContactName),
    text_atom(EmailValue, Email),
    text_atom(PhoneValue, Phone).

optional_json_atom(Dict, Key, Atom) :-
    (   get_dict(Key, Dict, Value)
    ->  text_atom(Value, Atom)
    ;   Atom = ''
    ).

matching_role(Username, Password, Role) :-
    (   account(Role, Username, StoredPassword),
        StoredPassword == Password
    ;   Role = user,
        authenticate_staff(Username, Password)
    ),
    !.

load_accounts :-
    required_environment('FISHSTOCK_ADMIN_USERNAME', AdminUsername),
    required_environment('FISHSTOCK_ADMIN_PASSWORD', AdminPassword),
    required_environment('FISHSTOCK_USER_USERNAME', UserUsername),
    required_environment('FISHSTOCK_USER_PASSWORD', UserPassword),
    (   AdminUsername \== UserUsername
    ->  true
    ;   throw(error(
            domain_error(distinct_usernames, AdminUsername),
            context(load_accounts/0, 'Admin and user usernames must differ')
        ))
    ),
    assertz(account(admin, AdminUsername, AdminPassword)),
    assertz(account(user, UserUsername, UserPassword)).


required_environment(Name, Value) :-
    (   getenv(Name, RawValue),
        text_atom(RawValue, Value),
        Value \= ''
    ->  true
    ;   throw(error(
            existence_error(environment_variable, Name),
            context(main/0, 'Set all four FISHSTOCK_* credentials before starting the server')
        ))
    ).

text_atom(Value, Atom) :-
    (   string(Value)
    ->  atom_string(Atom, Value)
    ;   atom(Value)
    ->  Atom = Value
    ).

:- initialization(main, main).

main :-
    load_accounts,
    initialize_inventory,
    initialize_workflow,
    initialize_staff_users,
    http_server(http_dispatch, [port(localhost:8000)]),
    format('FishStock is running at http://localhost:8000/~n', []),
    thread_get_message(_).
