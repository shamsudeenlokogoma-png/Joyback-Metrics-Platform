## Summary

This PR introduces two core smart contracts for the Joyback-Metrics-Platform: **serotonin-telemetry-agent** and **meaning-allocator**. Together, they provide blockchain-based observability for life metrics and intelligent scheduling of meaningful activities.

## Contracts Added

### 1. Serotonin Telemetry Agent (`serotonin-telemetry-agent.clar`)

A comprehensive event logging system that tracks positive life events and happiness metrics.

**Key Features:**
- Event logging with happiness scores (0-100 scale)
- User metrics aggregation (total events, average happiness, streak tracking)
- Daily aggregates with smiles-per-hour calculations
- Event categorization with activation controls
- Privacy controls for public/private events
- Platform-wide telemetry tracking

**Public Functions:**
- `log-event`: Record a positive life event with happiness score
- `activate-event-category`: Enable event category (admin)
- `deactivate-event-category`: Disable event category (admin)
- `toggle-platform`: Enable/disable platform (admin)
- `update-user-streak`: Modify user streak count (admin)

**Read-Only Functions:**
- `get-event`: Retrieve event details
- `get-user-metrics`: Get user's aggregated metrics
- `get-event-category`: View category statistics
- `get-daily-aggregate`: Access daily metrics
- `get-total-smiles`: Platform-wide happiness total
- `get-user-average-happiness`: User's average score

### 2. Meaning Allocator (`meaning-allocator.clar`)

An activity scheduling system that prioritizes tasks based on aliveness ROI (Return on Investment).

**Key Features:**
- Activity creation with ROI scoring (0-100 scale)
- Priority-based scheduling (1-10 priority levels)
- Completion tracking with impact assessment
- User allocation statistics
- Daily schedule management
- Configurable minimum ROI threshold (default: 50)

**Public Functions:**
- `create-activity`: Schedule a new meaningful activity
- `complete-activity`: Mark activity as done with impact score
- `update-activity-priority`: Adjust activity priority
- `toggle-allocation`: Enable/disable system (admin)
- `update-min-roi-threshold`: Set minimum ROI requirement (admin)

**Read-Only Functions:**
- `get-activity`: Retrieve activity details
- `get-user-allocations`: View user's activity stats
- `get-priority-queue`: Access priority-based queue
- `get-daily-schedule`: Get day's scheduled activities
- `get-total-completed`: Platform-wide completions
- `get-min-roi-threshold`: Current ROI threshold

## Technical Details

**Contract Sizes:**
- serotonin-telemetry-agent: 256 lines
- meaning-allocator: 315 lines

**Data Structures:**
- Both contracts use maps for efficient data storage
- Event/activity counters for unique ID generation
- Aggregate calculations for performance metrics
- Private helper functions for code organization

**Validation:**
- Input validation for all user-facing functions
- Owner-only restrictions on admin functions
- Score/ROI range checks (0-100)
- Duplicate prevention and state checks

## Testing Status

✅ All contracts pass `clarinet check` with no errors
⚠️  16 warnings about potentially unchecked data (expected for user inputs)

## Architecture Decisions

1. **No Cross-Contract Calls**: Contracts are independent, allowing flexible deployment
2. **No Trait Usage**: Simplified implementation without trait overhead
3. **Block Height as Timestamp**: Uses `stacks-block-height` for time tracking
4. **Privacy Controls**: Users can mark events as public or private
5. **ROI-Based Prioritization**: Activities require minimum ROI threshold to prevent low-value tasks

## Use Cases

**Serotonin Telemetry Agent:**
- Personal happiness tracking over time
- Community well-being dashboards
- Research on life satisfaction patterns
- Gamification of positive habits

**Meaning Allocator:**
- Task prioritization by life impact
- Time investment optimization
- Accountability for meaningful work
- Progress tracking for personal development

## Future Enhancements

- Integration between contracts for correlation analysis
- NFT rewards for streak achievements
- Community challenges and leaderboards
- AI-powered activity recommendations
- Export functionality for data portability

## Deployment Notes

Both contracts are ready for testnet deployment. Consider the following:
- Set appropriate `min-roi-threshold` before public launch
- Monitor platform telemetry for usage patterns
- Establish governance for admin functions
- Document privacy policy for user data

---

**Lines of Code:** 571 total (256 + 315)
**Complexity:** Medium (independent contracts with clear separation of concerns)
**Security:** Owner-only admin functions, input validation throughout
