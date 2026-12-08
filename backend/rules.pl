:- module(fishstock_rules, [
    product_status/3,
    replenishment_recommendation/10,
    set_product_stock/2,
    add_product/8,
    update_product/8,
    delete_product/1
]).

:- use_module(data, [product/8, save_inventory/0]).
:- use_module(library(lists)).

product_status(Stock, _, out_of_stock) :-
    Stock =:= 0,
    !.
product_status(Stock, ReorderPoint, low_stock) :-
    Stock =< ReorderPoint,
    !.
product_status(_, _, in_stock).

replenishment_recommendation(Id, Name, Category, Stock, ReorderPoint, TargetStock,
                             Unit, Supplier, Status, Quantity) :-
    product(Id, Name, Category, Stock, ReorderPoint, TargetStock, Unit, Supplier),
    product_status(Stock, ReorderPoint, Status),
    Status \= in_stock,
    Quantity is TargetStock - Stock,
    Quantity > 0.

set_product_stock(Id, Stock) :-
    atom(Id),
    integer(Stock),
    Stock >= 0,
    product(Id, Name, Category, _, ReorderPoint, TargetStock, Unit, Supplier),
    retract(fishstock_data:product(Id, Name, Category, _, ReorderPoint, TargetStock, Unit, Supplier)),
    assertz(fishstock_data:product(Id, Name, Category, Stock, ReorderPoint, TargetStock, Unit, Supplier)),
    save_inventory.

add_product(Id, Name, Category, Stock, ReorderPoint, TargetStock, Unit, Supplier) :-
    valid_product(Id, Name, Category, Stock, ReorderPoint, TargetStock, Unit, Supplier),
    \+ product(Id, _, _, _, _, _, _, _),
    assertz(fishstock_data:product(Id, Name, Category, Stock, ReorderPoint, TargetStock, Unit, Supplier)),
    save_inventory.

update_product(Id, Name, Category, Stock, ReorderPoint, TargetStock, Unit, Supplier) :-
    valid_product(Id, Name, Category, Stock, ReorderPoint, TargetStock, Unit, Supplier),
    retract(fishstock_data:product(Id, _, _, _, _, _, _, _)),
    assertz(fishstock_data:product(Id, Name, Category, Stock, ReorderPoint, TargetStock, Unit, Supplier)),
    save_inventory.

delete_product(Id) :-
    atom(Id),
    retract(fishstock_data:product(Id, _, _, _, _, _, _, _)),
    save_inventory.

valid_product(Id, Name, Category, Stock, ReorderPoint, TargetStock, Unit, Supplier) :-
    valid_identifier(Id),
    valid_text(Name),
    valid_text(Category),
    integer(Stock),
    Stock >= 0,
    integer(ReorderPoint),
    ReorderPoint >= 0,
    integer(TargetStock),
    TargetStock >= ReorderPoint,
    valid_text(Unit),
    valid_text(Supplier).

valid_identifier(Id) :-
    atom(Id),
    atom_chars(Id, Characters),
    Characters \= [],
    maplist(valid_identifier_character, Characters).

valid_identifier_character(Character) :-
    char_type(Character, alnum),
    !.
valid_identifier_character('_').
valid_identifier_character('-').

valid_text(Text) :-
    atom(Text),
    normalize_space(atom(Normalized), Text),
    Normalized \= ''.
