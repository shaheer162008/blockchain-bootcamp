// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

interface ILotteryCallback {
    function rawFulfillRandomWords(uint256 requestId, uint256[] calldata words) external;
}

/// @title MockVRFCoordinator — local stand-in for Chainlink VRF (Assignment 9).
/// @notice Records randomness requests and lets a test deliver a chosen word
///         through fulfill(). This is NOT secure randomness: whoever calls
///         fulfill picks the word. It only proves the request/callback flow
///         locally. A real deployment uses the network's Chainlink VRF
///         coordinator, a keyHash (gas lane) and a funded subscription.
contract MockVRFCoordinator {
    uint256 public nextRequestId = 1;
    uint256 public lastRequestId;
    address public lastRequester;

    event RandomWordsRequested(uint256 indexed requestId, address indexed requester);

    function requestRandomWords() external returns (uint256 requestId) {
        requestId = nextRequestId++;
        lastRequestId = requestId;
        lastRequester = msg.sender;
        emit RandomWordsRequested(requestId, msg.sender);
    }

    /// @notice Deliver one random word to the lottery for its pending request.
    function fulfill(address lottery, uint256 word) external {
        uint256[] memory words = new uint256[](1);
        words[0] = word;
        ILotteryCallback(lottery).rawFulfillRandomWords(lastRequestId, words);
    }
}
