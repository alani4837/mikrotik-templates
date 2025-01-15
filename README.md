# MikroTik Scripts Repository

A comprehensive collection of MikroTik RouterOS scripts and configurations for various networking scenarios. This repository contains tested and documented scripts for basic configurations, security implementations, and monitoring solutions.

## Repository Structure

```
mikrotik-scripts/
├── basic-configs/
│   ├── base-config.rsc          # Basic configuration template
│   ├── soho-config.rsc           # Small Office/Home Office configuration
│   ├── enterprise-branch.rsc     # Enterprise branch office setup
│   ├── isp-cpe.rsc              # ISP Customer Premise Equipment config
│   └── wisp-config.rsc          # Wireless ISP configuration
├── security/
│   ├── firewall-template.rsc   
│   ├── address-lists.rsc   
│   ├── layer7-filters.rsc
│   ├── vpn-configs.rsc   
│   └── auth-control.rsc       
├── monitoring/
│   ├── bandwidth-monitor.rsc
│   ├── backup-script.rsc
│   ├── log-management.rsc
│   └── health-check.rsc
```

## Installation Instructions

### Prerequisites
- MikroTik router running RouterOS v7.x or later
- Winbox or WebFig access to the router
- Basic understanding of RouterOS configuration
- FTP/SSH access (optional)

### Installing Scripts

1. **Using Winbox:**
   ```
   1. Download the required .rsc file
   2. Open Winbox and connect to your router
   3. Go to Files menu
   4. Drag and drop the .rsc file
   5. Terminal: /import file-name.rsc
   ```

2. **Using WebFig:**
   ```
   1. Navigate to Files menu
   2. Click Upload button
   3. Select the .rsc file
   4. System -> Scripts -> Run Script
   ```

3. **Using FTP:**
   ```
   1. Enable FTP service on router
   2. Use FTP client to upload scripts
   3. Connect via terminal
   4. Run: /import file-name.rsc
   ```

## Configuration Guides

### Basic Configuration
1. Start with the base template
2. Modify variables marked with <brackets>
3. Adjust IP addresses and interfaces
4. Import the configuration
5. Verify connectivity

### Security Implementation
1. Begin with firewall templates
2. Add address lists
3. Configure Layer 7 filters
4. Set up VPN if needed
5. Implement authentication

### Monitoring Setup
1. Configure email settings first
2. Set up bandwidth monitoring
3. Implement backup scripts
4. Configure log management
5. Enable health checks

## Best Practices

### General
- Always backup before making changes
- Test configurations in lab environment first
- Document all modifications
- Use strong passwords
- Keep RouterOS updated

### Security
- Disable unused services
- Change default passwords
- Use address lists for management access
- Implement logging
- Regular security audits

### Monitoring
- Set up email notifications
- Regular backup schedule
- Monitor system resources
- Keep logs organized
- Test alerts periodically


## Common Troubleshooting

### Configuration Issues
```
Problem: Configuration import fails
Solution: 
1. Check RouterOS version compatibility
2. Verify syntax in .rsc file
3. Import in safe mode if needed
```

### Connectivity Problems
```
Problem: No internet after config
Solutions:
1. Verify gateway configuration
2. Check DNS settings
3. Review firewall rules
4. Confirm NAT configuration
```

### VPN Issues
```
Problem: VPN tunnel down
Solutions:
1. Check firewall rules
2. Verify certificates/keys
3. Confirm IP addressing
4. Review routing configuration
```

### Monitoring Alerts
```
Problem: Not receiving alerts
Solutions:
1. Verify email settings
2. Check script scheduling
3. Review trigger conditions
4. Confirm SMTP server access
```

## Script Customization

### Modifying Scripts
1. Download the original script
2. Make a backup copy
3. Edit required parameters
4. Test in safe environment
5. Document changes
6. Deploy modified script

### Variables to Change
- IP addresses
- Interface names
- Email settings
- Monitoring thresholds
- Backup locations

## Support and Updates

- Check for script updates regularly
- Review MikroTik documentation
- Test new features in lab
- Maintain change log
- Report issues via repository

## Contributing

1. Fork the repository
2. Create feature branch
3. Commit changes
4. Submit pull request
5. Provide documentation

## License

This repository is licensed under the MIT License - see the LICENSE file for details.

## Acknowledgments

- MikroTik documentation
- Community contributors
- Testing volunteers

## Contact

For support or questions, create an issue in the repository or contact the maintainers.

Remember to replace all placeholder values and test thoroughly before production use.