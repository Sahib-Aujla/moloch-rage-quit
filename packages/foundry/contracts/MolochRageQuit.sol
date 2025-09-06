//SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;
import {console2} from "../lib/forge-std/src/console2.sol";

contract MolochRageQuit {
    error MolochRageQuit__NotAMember();
    error MolochRageQuit__InvalidContractAddress();
    error MolochRageQuit__ProposalDoesNotExist();
    error MolochRageQuit__MemberAlreadyVoted(address);
    error MolochRageQuit__DeadlineNotPassed(uint256);
    error MolochRageQuit__MajorityNotReached();
    error MolochRageQuit__ContractCallFailed(address);
    error MolochRageQuit__ContractAlreadyExecuted(address);
    error MolochRageQuit__InvalidDeadline();
    error MolochRageQuit__TransactionFailed();
    // Events
    event ProposalCreated(
        uint proposalId,
        address proposer,
        address contractToCall,
        bytes dataToCallWith,
        uint deadline
    );
    event MemberAdded(address newMember);
    event Voted(uint proposalId, address member);
    event ProposalExecuted(uint proposalId);
    event RageQuit(address member, uint returnedETH);

    struct Proposal {
        address proposer;
        address contractAddress;
        bytes contractData;
        uint256 deadline;
        uint256 votes;
        bool isExecuted;
        mapping(address => bool) voters;
    }

    mapping(address => uint256) s_shares;
    mapping(uint256 => Proposal) proposals;
    uint256 totalShares;
    uint256 s_proposals;

    constructor(uint initialShares) {
        s_shares[msg.sender] = initialShares;
        totalShares += initialShares;
    }

    modifier onlyMember() {
        if (s_shares[msg.sender] == 0) {
            revert MolochRageQuit__NotAMember();
        }
        _;
    }

    modifier onlyContract() {
        if (address(this) != msg.sender) {
            revert();
        }
        _;
    }

    modifier zeroAddress(address caller) {
        if (caller == address(0)) {
            revert MolochRageQuit__InvalidContractAddress();
        }
        _;
    }

    modifier nonMember() {
        if (s_shares[msg.sender] == 0) {
            revert MolochRageQuit__NotAMember();
        }
        _;
    }
    modifier isProposalExisting(uint pId) {
        if (proposals[pId].contractAddress == address(0)) {
            revert MolochRageQuit__ProposalDoesNotExist();
        }
        _;
    }

    function propose(
        address contractToCall,
        bytes memory data,
        uint deadline
    ) external onlyMember zeroAddress(contractToCall) {
        if (deadline == 0) {
            revert MolochRageQuit__InvalidDeadline();
        }
        s_proposals++;
        Proposal storage p = proposals[s_proposals];
        p.contractAddress = contractToCall;
        p.contractData = data;
        p.deadline = deadline;
        p.proposer = msg.sender;

        emit ProposalCreated(
            s_proposals,
            msg.sender,
            contractToCall,
            data,
            deadline
        );
    }

    function addMember(
        address newMember,
        uint shares
    ) external onlyContract zeroAddress(newMember) {
        s_shares[newMember] += shares;
        totalShares += shares;

        emit MemberAdded(newMember);
    }

    function vote(
        uint proposalId
    ) external nonMember isProposalExisting(proposalId) {
        Proposal storage p = proposals[proposalId];
        if (p.voters[msg.sender] == true) {
            revert MolochRageQuit__MemberAlreadyVoted(msg.sender);
        }
        p.votes += s_shares[msg.sender];
        p.voters[msg.sender] = true;
        emit Voted(proposalId, msg.sender);
    }

    function executeProposal(
        uint proposalId
    ) external isProposalExisting(proposalId) {
        //check deadline
        Proposal storage p = proposals[proposalId];
        if (p.deadline > block.timestamp) {
            revert MolochRageQuit__DeadlineNotPassed(p.deadline);
        }
        if (p.isExecuted == true) {
            revert MolochRageQuit__ContractAlreadyExecuted(p.contractAddress);
        }
        uint minVotes = (totalShares * 50) / 100;
        if (p.votes < minVotes) {
            revert MolochRageQuit__MajorityNotReached();
        }
        emit ProposalExecuted(proposalId);
        //execute the contract
        (bool success, ) = p.contractAddress.call(p.contractData);
        if (!success) {
            revert MolochRageQuit__ContractCallFailed(p.contractAddress);
        }
    }

    function rageQuit() public nonMember {
        uint256 ethToSend = (s_shares[msg.sender] * address(this).balance) /
            totalShares;

        s_shares[msg.sender] = 0;
        emit RageQuit(msg.sender, ethToSend);
        (bool success, ) = payable(msg.sender).call{value: ethToSend}("");
        if (!success) {
            revert MolochRageQuit__TransactionFailed();
        }
    }

    function getProposal(
        uint proposalId
    )
        external
        view
        isProposalExisting(proposalId)
        returns (
            address proposer,
            address contractAddr,
            bytes memory data,
            uint256 votes,
            uint256 deadline
        )
    {
        Proposal storage p = proposals[proposalId];
        return (
            p.proposer,
            p.contractAddress,
            p.contractData,
            p.votes,
            p.deadline
        );
    }

    function isMember(address member) external view returns (bool) {
        return s_shares[member] != 0;
    }

    receive() external payable {}

    fallback() external {
        rageQuit();
    }
}
