VibeVote

A Clarity smart contract enabling decentralized music discovery with tokenbased incentives for early adopters and accurate predictors. This implementation creates a communitydriven marketplace where listeners earn tokens for discovering trending songs early and making accurate trending predictions, while artists can promote their work through transparent, blockchainverified promotion campaigns.

Key Features:

 Early discovery reward system with timebased bonuses and play count multipliers
 Artist promotion payment system with configurable promotion costs and durations
 Trending prediction market where listeners compete on accuracy
 Dynamic trending score calculation based on discovery and play activity
 Comprehensive balance tracking and reward claiming mechanism
 Selfcontained Clarity implementation with zero external dependencies


Technical Implementation:

 Mapsbased storage for efficient data organization (songs, discoveries, predictions, balances)
 Readonly functions for reward calculation and queries
 Separate write and read operation access patterns
 Full Clarinet static analysis compliance with zero errors/warnings
 Productionready error handling with specific error codes for all failure cases
 Block heightbased time tracking for fairness and verifiability


Contract Functions:

 submitsong: Artists register new music
 paytopromote: Artists fund promotion campaigns
 discoversong: Listeners record early discoveries
 recordprediction: Listeners predict song popularity
 settleprediction: Contract owner confirms accuracy
 claimdiscoveryreward / claimpredictionreward: Listeners withdraw earned tokens
 Query functions for transparency and frontend integration


Use Cases:

 Music discovery platforms incentivizing early listeners
 Artist promotion and marketing automation
 Communitydriven music curation and trending prediction
 Transparent reward distribution for music industry participants
 Foundation for music NFT and DeFi integration

 🤝 Contributing

We welcome contributions! Please see our [Contributing Guidelines](CONTRIBUTING.md) for details.

 Development Setup
1. Install Clarinet
2. Clone the repository
3. Run `clarinet check` to validate contracts
4. Submit pull requests with comprehensive tests

 📄 License

This project is licensed under the MIT License,  see the LICENSE file for details.

 🛠️ Support

 Documentation
 [Stacks Documentation](https://docs.stacks.co/)
 [Clarity Language Reference](https://docs.stacks.co/clarity/)
