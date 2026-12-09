// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;

struct Users {
    address governor;
    address deployer;
    address provider;
    address operator;
    address payer;
    address dataServiceOperator;
    address paymentsDestination;
    address pauseGuardian;
}
