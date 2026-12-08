:- module(fishstock_workflow, [
    initialize_workflow/0,
    supplier/4,
    all_suppliers/1,
    add_supplier/4,
    update_supplier/4,
    delete_supplier/1,
    all_stock_movements/1,
    record_stock_movement/6,
    record_stock_adjustment/4,
    record_stock_adjustment_event/7,
    all_replenishment_orders/1,
    create_approved_replenishment/4
]).

:- use_module(data, [product/8]).
:- use_module(rules, [set_product_stock/2, replenishment_recommendation/10]).
:- use_module(library(http/json)).
:- use_module(library(lists)).
:- use_module(library(pairs)).
:- dynamic supplier/4.
:- dynamic stock_movement/11.
:- dynamic replenishment_order/10.

initialize_workflow :-
    workflow_file(File),
    (   exists_file(File)
    ->  load_workflow(File),
        seed_missing_suppliers
    ;   seed_suppliers
    ),
    save_workflow.

all_suppliers(Suppliers) :-
    findall(Name-Dict,
            ( supplier(Name, ContactName, Email, Phone),
              Dict = _{name: Name, contact_name: ContactName, email: Email, phone: Phone}
            ),
            Pairs),
    keysort(Pairs, Sorted),
    pairs_values(Sorted, Suppliers).

add_supplier(Name, ContactName, Email, Phone) :-
    valid_supplier(Name, ContactName, Email, Phone),
    \+ supplier(Name, _, _, _),
    assertz(supplier(Name, ContactName, Email, Phone)),
    save_workflow.

update_supplier(Name, ContactName, Email, Phone) :-
    valid_supplier(Name, ContactName, Email, Phone),
    retract(supplier(Name, _, _, _)),
    assertz(supplier(Name, ContactName, Email, Phone)),
    save_workflow.

delete_supplier(Name) :-
    atom(Name),
    \+ product(_, _, _, _, _, _, _, Name),
    retract(supplier(Name, _, _, _)),
    save_workflow.

all_stock_movements(Movements) :-
    findall(At-Dict,
            ( stock_movement(Id, ProductId, ProductName, Type, Quantity, Unit,
                             Reason, Actor, StockBefore, StockAfter, At),
              movement_dict(Id, ProductId, ProductName, Type, Quantity, Unit,
                            Reason, Actor, StockBefore, StockAfter, At, Dict)
            ),
            Pairs),
    keysort(Pairs, Ascending),
    reverse(Ascending, Descending),
    pairs_values(Descending, Movements).

record_stock_movement(ProductId, Type, Quantity, Reason, Actor, Movement) :-
    atom(ProductId),
    memberchk(Type, [stock_in, stock_out]),
    integer(Quantity),
    Quantity > 0,
    valid_optional_text(Reason),
    valid_text(Actor),
    product(ProductId, ProductName, _, StockBefore, _, _, Unit, _),
    movement_stock(Type, StockBefore, Quantity, StockAfter),
    set_product_stock(ProductId, StockAfter),
    (   Type == stock_in
    ->  mark_replenishments_received(ProductId, StockAfter)
    ;   true
    ),
    append_movement(ProductId, ProductName, Type, Quantity, Unit, Reason,
                    Actor, StockBefore, StockAfter, Movement).

record_stock_adjustment(ProductId, StockAfter, Actor, Result) :-
    atom(ProductId),
    integer(StockAfter),
    StockAfter >= 0,
    valid_text(Actor),
    product(ProductId, ProductName, _, StockBefore, ReorderPoint, _, Unit, _),
    set_product_stock(ProductId, StockAfter),
    (   StockAfter > ReorderPoint
    ->  mark_replenishments_received(ProductId, StockAfter)
    ;   true
    ),
    (   StockBefore =:= StockAfter
    ->  Result = _{changed: false}
    ;   Delta is abs(StockAfter - StockBefore),
        append_movement(ProductId, ProductName, stock_adjustment, Delta, Unit,
                        'Administrator stock correction', Actor, StockBefore,
                        StockAfter, Movement),
        Result = _{changed: true, movement: Movement}
    ).

record_stock_adjustment_event(ProductId, ProductName, Unit, StockBefore,
                              StockAfter, Actor, Movement) :-
    atom(ProductId),
    valid_text(ProductName),
    valid_text(Unit),
    integer(StockBefore),
    integer(StockAfter),
    StockBefore =\= StockAfter,
    valid_text(Actor),
    product(ProductId, _, _, _, ReorderPoint, _, _, _),
    (   StockAfter > ReorderPoint
    ->  mark_replenishments_received(ProductId, StockAfter)
    ;   true
    ),
    Delta is abs(StockAfter - StockBefore),
    append_movement(ProductId, ProductName, stock_adjustment, Delta, Unit,
                    'Stock changed while editing product', Actor, StockBefore,
                    StockAfter, Movement).

all_replenishment_orders(Orders) :-
    findall(At-Dict,
            ( replenishment_order(Id, ProductId, ProductName, Quantity, Unit,
                                  Supplier, Status, RequestedBy, ApprovedBy, At),
              order_dict(Id, ProductId, ProductName, Quantity, Unit, Supplier,
                         Status, RequestedBy, ApprovedBy, At, Dict)
            ),
            Pairs),
    keysort(Pairs, Ascending),
    reverse(Ascending, Descending),
    pairs_values(Descending, Orders).

create_approved_replenishment(ProductId, Quantity, Actor, Order) :-
    atom(ProductId),
    integer(Quantity),
    Quantity > 0,
    valid_text(Actor),
    replenishment_recommendation(ProductId, ProductName, _, _, _, _, Unit,
                                 Supplier, _, RecommendedQuantity),
    Quantity =:= RecommendedQuantity,
    \+ replenishment_order(_, ProductId, _, _, _, _, approved, _, _, _),
    get_time(At),
    make_record_id(order, Id),
    assertz(replenishment_order(Id, ProductId, ProductName, Quantity, Unit,
                                Supplier, approved, Actor, Actor, At)),
    save_workflow,
    order_dict(Id, ProductId, ProductName, Quantity, Unit, Supplier, approved,
               Actor, Actor, At, Order).

mark_replenishments_received(ProductId, StockAfter) :-
    product(ProductId, _, _, _, ReorderPoint, _, _, _),
    (   StockAfter > ReorderPoint
    ->  forall(
            ( replenishment_order(Id, ProductId, Name, Quantity, Unit, Supplier,
                                  approved, RequestedBy, ApprovedBy, At) ),
            ( retract(replenishment_order(Id, ProductId, Name, Quantity, Unit,
                                          Supplier, approved, RequestedBy,
                                          ApprovedBy, At)),
              assertz(replenishment_order(Id, ProductId, Name, Quantity, Unit,
                                          Supplier, received, RequestedBy,
                                          ApprovedBy, At))
            )
        )
    ;   true
    ).

movement_stock(stock_in, StockBefore, Quantity, StockAfter) :-
    StockAfter is StockBefore + Quantity.
movement_stock(stock_out, StockBefore, Quantity, StockAfter) :-
    StockBefore >= Quantity,
    StockAfter is StockBefore - Quantity.

append_movement(ProductId, ProductName, Type, Quantity, Unit, Reason, Actor,
                StockBefore, StockAfter, Movement) :-
    get_time(At),
    make_record_id(movement, Id),
    assertz(stock_movement(Id, ProductId, ProductName, Type, Quantity, Unit,
                           Reason, Actor, StockBefore, StockAfter, At)),
    save_workflow,
    movement_dict(Id, ProductId, ProductName, Type, Quantity, Unit, Reason,
                  Actor, StockBefore, StockAfter, At, Movement).

movement_dict(Id, ProductId, ProductName, Type, Quantity, Unit, Reason, Actor,
              StockBefore, StockAfter, At,
              _{id: Id, product_id: ProductId, product_name: ProductName,
                type: Type, quantity: Quantity, unit: Unit, reason: Reason,
                actor: Actor, stock_before: StockBefore, stock_after: StockAfter,
                occurred_at: At}).

order_dict(Id, ProductId, ProductName, Quantity, Unit, Supplier, Status,
           RequestedBy, ApprovedBy, At,
           _{id: Id, product_id: ProductId, product_name: ProductName,
             quantity: Quantity, unit: Unit, supplier: Supplier, status: Status,
             requested_by: RequestedBy, approved_by: ApprovedBy,
             created_at: At}).

valid_supplier(Name, ContactName, Email, Phone) :-
    valid_text(Name),
    valid_optional_text(ContactName),
    valid_optional_text(Email),
    valid_optional_text(Phone).

valid_optional_text(Text) :-
    atom(Text),
    ( Text == '' ; normalize_space(atom(Normalized), Text), Normalized \= '' ).

valid_text(Text) :-
    atom(Text),
    normalize_space(atom(Normalized), Text),
    Normalized \= ''.

seed_suppliers :-
    findall(Name, product(_, _, _, _, _, _, _, Name), Names0),
    sort(Names0, Names),
    forall(member(Name, Names), assertz(supplier(Name, '', '', ''))).

seed_missing_suppliers :-
    findall(Name, product(_, _, _, _, _, _, _, Name), Names0),
    sort(Names0, Names),
    forall((member(Name, Names), \+ supplier(Name, _, _, _)),
           assertz(supplier(Name, '', '', ''))).

load_workflow(File) :-
    setup_call_cleanup(
        open(File, read, Stream),
        json_read_dict(Stream, State),
        close(Stream)
    ),
    get_dict(suppliers, State, Suppliers),
    get_dict(movements, State, Movements),
    get_dict(replenishments, State, Orders),
    is_list(Suppliers),
    is_list(Movements),
    is_list(Orders),
    retractall(supplier(_, _, _, _)),
    retractall(stock_movement(_, _, _, _, _, _, _, _, _, _, _)),
    retractall(replenishment_order(_, _, _, _, _, _, _, _, _, _)),
    maplist(load_supplier, Suppliers),
    maplist(load_movement, Movements),
    maplist(load_order, Orders).

load_supplier(Dict) :-
    get_dict(name, Dict, Name0),
    get_dict(contact_name, Dict, Contact0),
    get_dict(email, Dict, Email0),
    get_dict(phone, Dict, Phone0),
    text_atom(Name0, Name),
    text_atom(Contact0, ContactName),
    text_atom(Email0, Email),
    text_atom(Phone0, Phone),
    assertz(supplier(Name, ContactName, Email, Phone)).

load_movement(Dict) :-
    get_dict(id, Dict, Id0),
    get_dict(product_id, Dict, ProductId0),
    get_dict(product_name, Dict, ProductName0),
    get_dict(type, Dict, Type0),
    get_dict(quantity, Dict, Quantity),
    get_dict(unit, Dict, Unit0),
    get_dict(reason, Dict, Reason0),
    get_dict(actor, Dict, Actor0),
    get_dict(stock_before, Dict, StockBefore),
    get_dict(stock_after, Dict, StockAfter),
    get_dict(occurred_at, Dict, At),
    maplist(text_atom, [Id0, ProductId0, ProductName0, Type0, Unit0, Reason0, Actor0],
            [Id, ProductId, ProductName, Type, Unit, Reason, Actor]),
    assertz(stock_movement(Id, ProductId, ProductName, Type, Quantity, Unit,
                           Reason, Actor, StockBefore, StockAfter, At)).

load_order(Dict) :-
    get_dict(id, Dict, Id0),
    get_dict(product_id, Dict, ProductId0),
    get_dict(product_name, Dict, ProductName0),
    get_dict(quantity, Dict, Quantity),
    get_dict(unit, Dict, Unit0),
    get_dict(supplier, Dict, Supplier0),
    get_dict(status, Dict, Status0),
    get_dict(requested_by, Dict, RequestedBy0),
    get_dict(approved_by, Dict, ApprovedBy0),
    get_dict(created_at, Dict, At),
    maplist(text_atom,
            [Id0, ProductId0, ProductName0, Unit0, Supplier0, Status0,
             RequestedBy0, ApprovedBy0],
            [Id, ProductId, ProductName, Unit, Supplier, Status, RequestedBy,
             ApprovedBy]),
    assertz(replenishment_order(Id, ProductId, ProductName, Quantity, Unit,
                                Supplier, Status, RequestedBy, ApprovedBy, At)).

save_workflow :-
    all_suppliers(Suppliers),
    all_stock_movements(Movements),
    all_replenishment_orders(Orders),
    State = _{suppliers: Suppliers, movements: Movements, replenishments: Orders},
    workflow_file(File),
    setup_call_cleanup(
        open(File, write, Stream),
        json_write_dict(Stream, State, [width(0)]),
        close(Stream)
    ).

make_record_id(Prefix, Id) :-
    get_time(At),
    Microseconds is round(At * 1000000),
    format(atom(Id), '~w-~d', [Prefix, Microseconds]).

workflow_file(File) :-
    source_file(initialize_workflow, Source),
    file_directory_name(Source, Directory),
    directory_file_path(Directory, 'workflow.json', File).

text_atom(Value, Atom) :-
    (   string(Value)
    ->  atom_string(Atom, Value)
    ;   atom(Value)
    ->  Atom = Value
    ).
