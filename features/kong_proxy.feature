Feature: 
  I want forwarded requests to be proxied through the 'tw_proxy' product
  So that I can verify the gateway is working and logging correctly

  Scenario: tw_proxy recieves a chat completion request
    Given tw_proxy gateway is running
    When I send a chat completion request 
    Then the request should be successful
    And the verbatim request should be logged to the filesystem
    And the verbatim response should be logged to the filesystem
    And the log should contain the request details
