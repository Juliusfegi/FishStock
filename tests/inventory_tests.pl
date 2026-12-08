:- begin_tests(inventory).

:- use_module('../backend/main').
:- use_module('../backend/accounts', [authenticate_staff/2]).

test(zero_stock_is_out_of_stock) :-
    product_status(0, 10, out_of_stock).

test(stock_at_reorder_point_is_low) :-
    product_status(10, 10, low_stock).

test(stock_above_reorder_point_is_healthy) :-
    product_status(11, 10, in_stock).

test(recommendation_reaches_target_stock) :-
    replenishment_recommendation(sinker_2oz, _, _, 0, 10, 30, _, _, out_of_stock, 30).

test(healthy_item_has_no_recommendation, [fail]) :-
    replenishment_recommendation(nylon_line, _, _, _, _, _, _, _, _, _).

test(negative_stock_is_rejected, [fail]) :-
    set_product_stock(nylon_line, -1).

test(new_product_with_negative_stock_is_rejected, [fail]) :-
    add_product(test_bobber, 'Test Bobber', 'Accessories', -1, 2, 10, piece, 'Test Supplier').

test(target_below_reorder_point_is_rejected, [fail]) :-
    add_product(test_bobber, 'Test Bobber', 'Accessories', 2, 10, 5, piece, 'Test Supplier').

test(duplicate_product_id_is_rejected, [fail]) :-
    add_product(nylon_line, 'Duplicate Line', 'Fishing Line', 2, 1, 5, roll, 'Test Supplier').

test(stock_out_cannot_exceed_available_stock, [fail]) :-
    record_stock_movement(sinker_2oz, stock_out, 999999999, '', 'test', _).

test(stock_movement_requires_positive_quantity, [fail]) :-
    record_stock_movement(nylon_line, stock_in, 0, '', 'test', _).

test(supplier_in_use_is_protected,
     [setup(assertz(fishstock_workflow:supplier('San Juan Marine Supply', '', '', ''))),
      cleanup(retractall(fishstock_workflow:supplier('San Juan Marine Supply', _, _, _))),
      fail]) :-
    delete_supplier('San Juan Marine Supply').

test(approval_quantity_must_match_current_recommendation, [fail]) :-
    replenishment_recommendation(sinker_2oz, _, _, _, _, _, _, _, _, Quantity),
    StaleQuantity is Quantity + 1,
    create_approved_replenishment(sinker_2oz, StaleQuantity, 'admin', _).

test(managed_staff_password_is_verified_from_hash,
     [setup((crypto:crypto_password_hash('validation-password', Hash),
             assertz(fishstock_accounts:managed_user('test_staff', Hash, 0.0)))),
      cleanup(retractall(fishstock_accounts:managed_user('test_staff', _, _)))]) :-
    authenticate_staff('test_staff', 'validation-password'),
    \+ authenticate_staff('test_staff', 'incorrect-password').

:- end_tests(inventory).

:- initialization(run_tests, main).
