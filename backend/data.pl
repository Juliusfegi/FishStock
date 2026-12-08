:- module(fishstock_data, [
    product/8,
    initialize_inventory/0,
    save_inventory/0,
    reset_inventory/0
]).

:- use_module(library(http/json)).
:- use_module(library(lists)).
:- dynamic product/8.

product(nylon_line, 'Nylon Fishing Line', 'Fishing Line', 42, 20, 60, roll, 'San Juan Marine Supply').
product(braided_line, 'Braided Fishing Line', 'Fishing Line', 12, 15, 45, spool, 'Visayas Tackle Co.').
product(hooks_size_6, 'Circle Hooks Size 6', 'Hooks', 8, 20, 50, pack, 'San Juan Marine Supply').
product(hooks_size_10, 'Circle Hooks Size 10', 'Hooks', 34, 15, 40, pack, 'San Juan Marine Supply').
product(sinker_2oz, 'Lead Sinker 2 oz', 'Sinkers', 0, 10, 30, piece, 'Coastal Angler Goods').
product(sinker_4oz, 'Lead Sinker 4 oz', 'Sinkers', 18, 12, 36, piece, 'Coastal Angler Goods').
product(floats, 'Fishing Floats', 'Accessories', 25, 12, 36, piece, 'Visayas Tackle Co.').
product(rod_maintenance, 'Rod Maintenance Kit', 'Tools', 5, 6, 18, kit, 'Pacific Fishing Essentials').

reset_inventory :-
    retractall(product(_, _, _, _, _, _, _, _)),
    assertz(product(nylon_line, 'Nylon Fishing Line', 'Fishing Line', 42, 20, 60, roll, 'San Juan Marine Supply')),
    assertz(product(braided_line, 'Braided Fishing Line', 'Fishing Line', 12, 15, 45, spool, 'Visayas Tackle Co.')),
    assertz(product(hooks_size_6, 'Circle Hooks Size 6', 'Hooks', 8, 20, 50, pack, 'San Juan Marine Supply')),
    assertz(product(hooks_size_10, 'Circle Hooks Size 10', 'Hooks', 34, 15, 40, pack, 'San Juan Marine Supply')),
    assertz(product(sinker_2oz, 'Lead Sinker 2 oz', 'Sinkers', 0, 10, 30, piece, 'Coastal Angler Goods')),
    assertz(product(sinker_4oz, 'Lead Sinker 4 oz', 'Sinkers', 18, 12, 36, piece, 'Coastal Angler Goods')),
    assertz(product(floats, 'Fishing Floats', 'Accessories', 25, 12, 36, piece, 'Visayas Tackle Co.')),
    assertz(product(rod_maintenance, 'Rod Maintenance Kit', 'Tools', 5, 6, 18, kit, 'Pacific Fishing Essentials')).

initialize_inventory :-
    inventory_file(File),
    (   exists_file(File)
    ->  load_inventory(File)
    ;   reset_inventory,
        save_inventory
    ).

save_inventory :-
    inventory_file(File),
    findall(_{
        id: Id,
        name: Name,
        category: Category,
        stock: Stock,
        reorder_point: ReorderPoint,
        target_stock: TargetStock,
        unit: Unit,
        supplier: Supplier
    }, product(Id, Name, Category, Stock, ReorderPoint, TargetStock, Unit, Supplier), Products),
    setup_call_cleanup(
        open(File, write, Stream),
        json_write_dict(Stream, Products, [width(0)]),
        close(Stream)
    ).

inventory_file(File) :-
    source_file(initialize_inventory, Source),
    file_directory_name(Source, Directory),
    directory_file_path(Directory, 'inventory.json', File).

load_inventory(File) :-
    setup_call_cleanup(
        open(File, read, Stream),
        json_read_dict(Stream, Products),
        close(Stream)
    ),
    is_list(Products),
    retractall(product(_, _, _, _, _, _, _, _)),
    maplist(load_product, Products).

load_product(Dict) :-
    get_dict(id, Dict, Id0),
    get_dict(name, Dict, Name0),
    get_dict(category, Dict, Category0),
    get_dict(stock, Dict, Stock),
    get_dict(reorder_point, Dict, ReorderPoint),
    get_dict(target_stock, Dict, TargetStock),
    get_dict(unit, Dict, Unit0),
    get_dict(supplier, Dict, Supplier0),
    text_atom(Id0, Id),
    text_atom(Name0, Name),
    text_atom(Category0, Category),
    text_atom(Unit0, Unit),
    text_atom(Supplier0, Supplier),
    integer(Stock),
    integer(ReorderPoint),
    integer(TargetStock),
    assertz(product(Id, Name, Category, Stock, ReorderPoint, TargetStock, Unit, Supplier)).

text_atom(Value, Atom) :-
    (   string(Value)
    ->  atom_string(Atom, Value)
    ;   atom(Value)
    ->  Atom = Value
    ).
